{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.frost.home.apps.ai.mcp;
  sledCfg = config.frost.home.apps.ai.sled;
  yamlFormat = pkgs.formats.yaml {};
  gatewayConfigPath = "${config.xdg.configHome}/mcp-gateway/gateway.yaml";

  colabMcpWrapper = pkgs.writeShellApplication {
    name = "colab-mcp";
    runtimeInputs = [pkgs.uv pkgs.git pkgs.python3];
    text = ''
      exec uvx git+https://github.com/googlecolab/colab-mcp "$@"
    '';
  };

  builtInServers =
    lib.optionalAttrs cfg.sled.enable {
      sled =
        if cfg.sled.transport == "http"
        then {
          url = "http://${sledCfg.http.host}:${toString sledCfg.http.port}${sledCfg.http.path}";
        }
        else {
          command = "${config.programs.sled.package}/bin/sled";
          args = ["serve"];
        };
    }
    // lib.optionalAttrs cfg.nixos.enable {
      nixos = {
        command = "${pkgs.mcp-nixos}/bin/mcp-nixos";
      };
    }
    // lib.optionalAttrs cfg.context7.enable {
      context7 = {
        command = "${pkgs.context7-mcp}/bin/context7-mcp";
      };
    }
    // lib.optionalAttrs cfg.fetch.enable {
      fetch = {
        command = "${pkgs.mcp-server-fetch}/bin/mcp-server-fetch";
      };
    }
    // lib.optionalAttrs cfg.filesystem.enable {
      filesystem = {
        command = "${pkgs.mcp-server-filesystem}/bin/mcp-server-filesystem";
        args = cfg.filesystem.allowedPaths;
      };
    }
    // lib.optionalAttrs cfg.git.enable {
      git = {
        command = "${pkgs.mcp-server-git}/bin/mcp-server-git";
      };
    }
    // lib.optionalAttrs cfg.memory.enable {
      memory = {
        command = "${pkgs.mcp-server-memory}/bin/mcp-server-memory";
      };
    }
    // lib.optionalAttrs cfg.sequentialThinking.enable {
      sequential-thinking = {
        command = "${pkgs.mcp-server-sequential-thinking}/bin/mcp-server-sequential-thinking";
      };
    }
    // lib.optionalAttrs cfg.playwright.enable {
      playwright = {
        command = "${pkgs.playwright-mcp}/bin/playwright-mcp";
      };
    }
    // lib.optionalAttrs cfg.colab.enable {
      colab = {
        command = "${colabMcpWrapper}/bin/colab-mcp";
      };
    }
    // lib.optionalAttrs cfg.github.enable {
      github =
        {
          command = "${pkgs.github-mcp-server}/bin/github-mcp-server";
          args = ["stdio"];
        }
        // lib.optionalAttrs (cfg.github.tokenFile != null) {
          env.GITHUB_PERSONAL_ACCESS_TOKEN.file = cfg.github.tokenFile;
        };
    };

  allDeclaredServers = builtInServers // cfg.extraServers;

  toGatewayBackend = name: server: let
    wrapped = lib.hm.mcp.wrapEnvFilesCommand {inherit pkgs name;} server;
    isEnabled = (server.enabled or null) != false && (server.disabled or false) != true;
    isHttp = (wrapped.url or null) != null;
    cmdTokens = [(toString wrapped.command)] ++ (wrapped.args or []);
    cmdStr = lib.concatStringsSep " " (
      map (s: if lib.hasInfix " " s then lib.escapeShellArg s else s) cmdTokens
    );
  in
    if isHttp
    then
      {
        http_url = wrapped.url;
        streamable_http = !(lib.hasSuffix "/sse" wrapped.url);
        enabled = isEnabled;
      }
      // lib.optionalAttrs ((wrapped.headers or {}) != {}) {
        inherit (wrapped) headers;
      }
    else
      {
        command = cmdStr;
        enabled = isEnabled;
      }
      // lib.optionalAttrs ((wrapped.env or {}) != {}) {
        env = wrapped.env;
      };

  convertedBackends = lib.mapAttrs toGatewayBackend allDeclaredServers;
  gatewayBackends = convertedBackends // cfg.gateway.extraBackends;

  gatewayConfig = lib.recursiveUpdate {
    server = {
      host = cfg.gateway.host;
      port = cfg.gateway.port;
    };
    auth = {
      enabled = false;
    };
    meta_mcp =
      {
        enabled = cfg.gateway.metaMcp;
        cache_tools = true;
      }
      // lib.optionalAttrs (cfg.gateway.surfacedTools != []) {
        surfaced_tools = cfg.gateway.surfacedTools;
      };
    backends = gatewayBackends;
  }
  cfg.gateway.extraSettings;

  gatewayDeclaredFile = yamlFormat.generate "mcp-gateway-declared.yaml" gatewayConfig;

  mcpTuiPkg = pkgs.writeShellApplication {
    name = "mcp-tui";
    runtimeInputs = [cfg.gateway.package pkgs.fzf pkgs.yq-go pkgs.jq];
    text = ''
      CFG="''${MCP_GATEWAY_CONFIG:-''${XDG_CONFIG_HOME:-$HOME/.config}/mcp-gateway/gateway.yaml}"
      DECLARED="''${XDG_CONFIG_HOME:-$HOME/.config}/mcp-gateway/declared-backends.json"

      ensure_cfg() {
        if [[ ! -f "$CFG" ]]; then
          mkdir -p "$(dirname "$CFG")"
          printf 'backends: {}\n' > "$CFG"
        fi
      }

      is_declared() {
        local name="$1"
        if [[ -f "$DECLARED" ]]; then
          jq -e --arg n "$name" 'index($n) != null' "$DECLARED" >/dev/null 2>&1
        else
          return 1
        fi
      }

      cmd_list() {
        ensure_cfg
        local names
        names="$(yq -r '.backends // {} | keys | .[]' "$CFG" 2>/dev/null || true)"
        if [[ -z "$names" ]]; then
          echo "No backends configured in $CFG"
          return 0
        fi
        while IFS= read -r name; do
          [[ -z "$name" ]] && continue
          local enabled origin kind target
          enabled="$(yq -r ".backends.\"$name\".enabled // true" "$CFG")"
          if is_declared "$name"; then
            origin="nix"
          else
            origin="live"
          fi
          if [[ "$(yq -r ".backends.\"$name\" | has(\"http_url\")" "$CFG")" == "true" ]]; then
            kind="http"
            target="$(yq -r ".backends.\"$name\".http_url" "$CFG")"
          elif [[ "$(yq -r ".backends.\"$name\" | has(\"a2a_url\")" "$CFG")" == "true" ]]; then
            kind="a2a"
            target="$(yq -r ".backends.\"$name\".a2a_url" "$CFG")"
          else
            kind="stdio"
            target="$(yq -r ".backends.\"$name\".command // \"\"" "$CFG")"
          fi
          printf '%-20s [%-4s] [%-8s] %-6s %s\n' "$name" "$origin" "$( [[ "$enabled" == "true" ]] && echo enabled || echo disabled )" "$kind" "$target"
        done <<< "$names"
      }

      cmd_toggle() {
        local name="$1"
        ensure_cfg
        local cur next
        cur="$(yq -r ".backends.\"$name\".enabled // true" "$CFG")"
        if [[ "$cur" == "true" ]]; then
          next="false"
        else
          next="true"
        fi
        yq -i ".backends.\"$name\".enabled = $next" "$CFG"
        echo "Set '$name' enabled=$next in $CFG (gateway hot-reloads automatically)"
      }

      cmd_promote() {
        local name="$1"
        ensure_cfg
        local json
        json="$(yq -o=json ".backends.\"$name\" // null" "$CFG")"
        if [[ "$json" == "null" || -z "$json" ]]; then
          echo "Backend '$name' not found in $CFG" >&2
          return 1
        fi
        echo "# Paste into Glacier (e.g. users/usurper.nix) under frost.home.apps.ai.mcp:"
        if jq -e 'has("a2a_url")' <<< "$json" >/dev/null 2>&1; then
          local a2a_url
          a2a_url="$(jq -r '.a2a_url' <<< "$json")"
          printf 'gateway.extraBackends.%s = {\n  a2a_url = %s;\n};\n' "$name" "$(jq -Rn --arg s "$a2a_url" '$s')"
        elif jq -e 'has("http_url")' <<< "$json" >/dev/null 2>&1; then
          jq -r --arg name "$name" '
            "extraServers." + $name + " = {\n  url = " + (.http_url | @json) + ";" +
            (if (.headers // {} | length) > 0 then "\n  headers = " + (.headers | to_entries | map("    " + .key + " = " + (.value | @json) + ";") | join("\n")) + "\n  ;" else "" end) +
            "\n};"
          ' <<< "$json"
        else
          jq -r --arg name "$name" '
            (.command // "") as $cmd |
            (if ($cmd | test("[\u0027\"|&;<>()]")) then ["sh", "-c", $cmd] else ($cmd | split(" ") | map(select(length > 0))) end) as $parts |
            "extraServers." + $name + " = {\n  command = " + (($parts[0] // "") | @json) + ";" +
            (if ($parts | length) > 1 then "\n  args = [ " + ($parts[1:] | map(@json) | join(" ")) + " ];" else "" end) +
            (if (.env // {} | length) > 0 then "\n  env = {\n" + (.env | to_entries | map("    " + .key + " = " + (.value | @json) + ";") | join("\n")) + "\n  };" else "" end) +
            "\n};"
          ' <<< "$json"
        fi
      }

      cmd_remove() {
        local name="$1"
        ensure_cfg
        if is_declared "$name"; then
          echo "Note: '$name' is declared in Nix (Glacier). Removing it now only affects the live gateway until the next rebuild."
        fi
        mcp-gateway remove -c "$CFG" "$name"
      }

      cmd_tui() {
        ensure_cfg
        while true; do
          local list_output choice name action
          list_output="$(cmd_list)"
          choice="$(
            {
              echo "[+] Add new MCP backend"
              echo "[?] Doctor (health check)"
              echo "[%] Stats (token savings)"
              echo "[e] Edit gateway.yaml"
              echo "$list_output"
            } | fzf --height=80% --border --prompt="mcp-tui ($CFG)> " \
              --header="Enter: act on item | Esc: quit" \
              --preview="item=\$(echo {} | awk '{print \$1}'); if [[ \"\$item\" != '['* ]]; then yq -C \".backends.\\\"\$item\\\"\" \"$CFG\" 2>/dev/null; else echo \"Action: {}\"; fi" || true
          )"
          [[ -z "$choice" ]] && break
          case "$choice" in
            "[+] Add new MCP backend")
              read -r -p "Backend name: " name
              [[ -z "$name" ]] && continue
              read -r -p "Command or http_url (leave blank for built-in registry): " spec
              if [[ -z "$spec" ]]; then
                mcp-gateway add -c "$CFG" "$name" || true
              elif [[ "$spec" == http://* || "$spec" == https://* ]]; then
                mcp-gateway add -c "$CFG" --url "$spec" "$name" || true
              else
                mcp-gateway add -c "$CFG" --command "$spec" "$name" || true
              fi
              read -r -p "Press Enter to continue..." _
              ;;
            "[?] Doctor (health check)")
              mcp-gateway doctor -c "$CFG" || true
              read -r -p "Press Enter to continue..." _
              ;;
            "[%] Stats (token savings)")
              mcp-gateway stats -c "$CFG" || true
              read -r -p "Press Enter to continue..." _
              ;;
            "[e] Edit gateway.yaml")
              "''${EDITOR:-nvim}" "$CFG"
              ;;
            *)
              name="$(awk '{print $1}' <<< "$choice")"
              [[ -z "$name" ]] && continue
              action="$(printf '%s\n' "toggle" "promote (print Nix snippet)" "remove" "back" | fzf --height=30% --border --prompt="$name> " || true)"
              case "$action" in
                "toggle") cmd_toggle "$name" ;;
                "promote (print Nix snippet)") cmd_promote "$name"; read -r -p "Press Enter to continue..." _ ;;
                "remove") cmd_remove "$name"; read -r -p "Press Enter to continue..." _ ;;
                *) ;;
              esac
              ;;
          esac
        done
      }

      sub="''${1:-tui}"
      if [[ $# -gt 0 ]]; then
        shift
      fi
      case "$sub" in
        tui) cmd_tui ;;
        list) cmd_list ;;
        add) ensure_cfg; exec mcp-gateway add -c "$CFG" "$@" ;;
        remove) [[ $# -ge 1 ]] || { echo "Usage: mcp-tui remove <name>" >&2; exit 1; }; cmd_remove "$1" ;;
        toggle) [[ $# -ge 1 ]] || { echo "Usage: mcp-tui toggle <name>" >&2; exit 1; }; cmd_toggle "$1" ;;
        promote) [[ $# -ge 1 ]] || { echo "Usage: mcp-tui promote <name>" >&2; exit 1; }; cmd_promote "$1" ;;
        doctor) ensure_cfg; exec mcp-gateway doctor -c "$CFG" "$@" ;;
        stats) ensure_cfg; exec mcp-gateway stats -c "$CFG" "$@" ;;
        edit) ensure_cfg; exec "''${EDITOR:-nvim}" "$CFG" ;;
        ui) echo "http://${cfg.gateway.host}:${toString cfg.gateway.port}/ui" ;;
        -h|--help|help)
          cat <<'EOF'
      mcp-tui — Mixed declarative + mutable MCP Gateway manager

      Usage:
        mcp-tui                  Launch interactive fzf manager
        mcp-tui list             List backends ([nix] vs [live], enabled, transport)
        mcp-tui add <args...>    Add a live backend (passes -c $MCP_GATEWAY_CONFIG)
        mcp-tui toggle <name>    Enable/disable a backend in gateway.yaml
        mcp-tui remove <name>    Remove a backend from gateway.yaml
        mcp-tui promote <name>   Print Nix snippet to promote a live backend to Glacier
        mcp-tui doctor           Run mcp-gateway health check
        mcp-tui stats            Show token savings & invocation stats
        mcp-tui edit             Open gateway.yaml in $EDITOR
        mcp-tui ui               Print gateway web dashboard URL
      EOF
          ;;
        *)
          echo "Unknown subcommand: $sub (try mcp-tui --help)" >&2
          exit 1
          ;;
      esac
    '';
  };
in {
  options.frost.home.apps.ai.mcp = {
    enable = lib.mkEnableOption "Unified declarative MCP server registry";

    sled = {
      enable = lib.mkOption {
        type = lib.types.bool;
        default = sledCfg.enable;
        description = "Register Sled in the shared MCP server registry.";
      };

      transport = lib.mkOption {
        type = lib.types.enum ["stdio" "http"];
        default = "stdio";
        description = "Transport used by clients when connecting to Sled.";
      };
    };

    nixos.enable = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Enable mcp-nixos (NixOS/Home Manager/nixpkgs option & package search).";
    };

    context7.enable = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Enable context7-mcp for up-to-date library documentation.";
    };

    fetch.enable = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Enable mcp-server-fetch for web content retrieval.";
    };

    filesystem = {
      enable = lib.mkEnableOption "mcp-server-filesystem";
      allowedPaths = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        default = [config.home.homeDirectory];
        description = "Directories exposed to mcp-server-filesystem.";
      };
    };

    git.enable = lib.mkEnableOption "mcp-server-git";
    memory.enable = lib.mkEnableOption "mcp-server-memory";
    sequentialThinking.enable = lib.mkEnableOption "mcp-server-sequential-thinking";
    playwright.enable = lib.mkEnableOption "playwright-mcp";
    colab.enable = lib.mkEnableOption "Google Colab MCP server (googlecolab/colab-mcp via uvx)";

    github = {
      enable = lib.mkEnableOption "github-mcp-server";
      tokenFile = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
        example = "/run/secrets/github_token";
        description = "Path to a file containing GITHUB_PERSONAL_ACCESS_TOKEN.";
      };
    };

    extraServers = lib.mkOption {
      type = lib.types.attrsOf lib.types.anything;
      default = {};
      description = "Additional custom MCP server definitions merged into `programs.mcp.servers`.";
    };

    gateway = {
      enable = lib.mkEnableOption "Multiplex MCP servers through mcp-gateway (Meta-MCP + live hot-reload)";

      package = lib.mkOption {
        type = lib.types.package;
        default = pkgs.mcp-gateway;
        description = "The mcp-gateway package to use.";
      };

      host = lib.mkOption {
        type = lib.types.str;
        default = "127.0.0.1";
        description = "Bind address for mcp-gateway HTTP listener.";
      };

      port = lib.mkOption {
        type = lib.types.port;
        default = 39400;
        description = "Listen port for mcp-gateway HTTP listener.";
      };

      metaMcp = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Enable Meta-MCP progressive tool discovery mode for ~90%+ context token savings.";
      };

      routeClients = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Expose only the single mcp-gateway HTTP endpoint in `programs.mcp.servers`; place all backend servers inside `gateway.yaml`.";
      };

      mutable = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Mixed declarative + mutable mode: merge Nix-declared backends into writable `~/.config/mcp-gateway/gateway.yaml` on activation so ad-hoc servers survive rebuilds.";
      };

      surfacedTools = lib.mkOption {
        type = lib.types.listOf (lib.types.submodule {
          options = {
            server = lib.mkOption {type = lib.types.str;};
            tool = lib.mkOption {type = lib.types.str;};
          };
        });
        default = [];
        description = "Optional high-frequency backend tools pinned directly in `tools/list` alongside Meta-MCP.";
      };

      extraBackends = lib.mkOption {
        type = lib.types.attrsOf lib.types.anything;
        default = {};
        description = "Additional raw mcp-gateway backend entries (e.g. A2A agents with `a2a_url` or OAuth backends).";
      };

      extraSettings = lib.mkOption {
        type = lib.types.attrs;
        default = {};
        description = "Additional top-level `gateway.yaml` settings merged via `lib.recursiveUpdate`.";
      };

      tui.enable = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Install interactive `mcp-tui` helper for live add/remove/inspect/promote-to-Nix workflows.";
      };
    };
  };

  config = lib.mkIf cfg.enable (lib.mkMerge [
    {
      programs.mcp = {
        enable = true;
        servers =
          if (cfg.gateway.enable && cfg.gateway.routeClients)
          then {
            gateway = {
              url = "http://${cfg.gateway.host}:${toString cfg.gateway.port}/mcp";
            };
          }
          else allDeclaredServers;
      };
    }

    (lib.mkIf cfg.gateway.enable {
      home.packages =
        [cfg.gateway.package]
        ++ lib.optional cfg.gateway.tui.enable mcpTuiPkg;

      home.sessionVariables.MCP_GATEWAY_CONFIG = gatewayConfigPath;

      xdg.configFile."mcp-gateway/declared-backends.json".text =
        builtins.toJSON (builtins.attrNames gatewayBackends);

      xdg.configFile."mcp-gateway/gateway.yaml" = lib.mkIf (!cfg.gateway.mutable) {
        source = gatewayDeclaredFile;
      };

      home.activation.mcpGatewayConfig = lib.mkIf cfg.gateway.mutable (
        lib.hm.dag.entryAfter ["linkGeneration"] (
          lib.hm.generators.mkImpureConfigMerger {
            inherit pkgs;
            format = "yaml";
            empty = "{}";
            path = gatewayConfigPath;
            staticSettings = gatewayDeclaredFile;
            jqOperation = "$dynamic * $static";
          }
        )
      );

      systemd.user.services.mcp-gateway = {
        Unit = {
          Description = "Universal MCP Gateway (Meta-MCP Multiplexer)";
          After = ["network.target"];
        };
        Service = {
          ExecStart = "${lib.getExe cfg.gateway.package} serve --config ${gatewayConfigPath}";
          Environment = ["PATH=${config.home.profileDirectory}/bin:/run/current-system/sw/bin"];
          Restart = "on-failure";
          RestartSec = 3;
        };
        Install = {
          WantedBy = ["default.target"];
        };
      };
    })
  ]);
}
