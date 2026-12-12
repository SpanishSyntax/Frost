{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.frost.home.apps.ai.mcp;
  gatewayLinkPath = "${config.xdg.configHome}/mcp-gateway/gateway.yaml";
  gatewayLivePath =
    if cfg.manageConfig
    then toString (config.frost.home.environment.mkImpureSource "mcp-gateway/gateway.yaml")
    else gatewayLinkPath;

  colabMcpWrapper = pkgs.writeShellApplication {
    name = "colab-mcp";
    runtimeInputs = [pkgs.uv pkgs.git pkgs.python3];
    text = ''
      exec uvx git+https://github.com/googlecolab/colab-mcp "$@"
    '';
  };

  enabledServerPackages =
    lib.optional cfg.packages.nixos.enable pkgs.mcp-nixos
    ++ lib.optional cfg.packages.context7.enable pkgs.context7-mcp
    ++ lib.optional cfg.packages.fetch.enable pkgs.mcp-server-fetch
    ++ lib.optional cfg.packages.colab.enable colabMcpWrapper
    ++ lib.optional cfg.packages.filesystem.enable pkgs.mcp-server-filesystem
    ++ lib.optional cfg.packages.git.enable pkgs.mcp-server-git
    ++ lib.optional cfg.packages.memory.enable pkgs.mcp-server-memory
    ++ lib.optional cfg.packages.sequentialThinking.enable pkgs.mcp-server-sequential-thinking
    ++ lib.optional cfg.packages.playwright.enable pkgs.playwright-mcp
    ++ lib.optional cfg.packages.github.enable pkgs.github-mcp-server
    ++ cfg.packages.extra;

  mcpTuiPkg = pkgs.writeShellApplication {
    name = "mcp-tui";
    runtimeInputs = [cfg.package pkgs.fzf pkgs.yq-go];
    text = ''
      RAW_CFG="''${MCP_GATEWAY_CONFIG:-''${XDG_CONFIG_HOME:-$HOME/.config}/mcp-gateway/gateway.yaml}"
      CFG="$(readlink -f "$RAW_CFG" 2>/dev/null || printf '%s' "$RAW_CFG")"

      ensure_cfg() {
        if [[ ! -f "$CFG" ]]; then
          mkdir -p "$(dirname "$CFG")"
          printf 'backends: {}\n' > "$CFG"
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
          local enabled kind target
          enabled="$(yq -r ".backends.\"$name\".enabled // true" "$CFG")"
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
          printf '%-20s [%-8s] %-6s %s\n' "$name" "$( [[ "$enabled" == "true" ]] && echo enabled || echo disabled )" "$kind" "$target"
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

      cmd_remove() {
        local name="$1"
        ensure_cfg
        mcp-gateway remove -c "$CFG" "$name"
      }

      cmd_tui() {
        ensure_cfg
        while true; do
          local list_output choice name action spec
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
              action="$(printf '%s\n' "toggle" "remove" "back" | fzf --height=25% --border --prompt="$name> " || true)"
              case "$action" in
                "toggle") cmd_toggle "$name" ;;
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
        doctor) ensure_cfg; exec mcp-gateway doctor -c "$CFG" "$@" ;;
        stats) ensure_cfg; exec mcp-gateway stats -c "$CFG" "$@" ;;
        edit) ensure_cfg; exec "''${EDITOR:-nvim}" "$CFG" ;;
        ui) echo "http://${cfg.host}:${toString cfg.port}/ui" ;;
        -h|--help|help)
          cat <<'EOF'
      mcp-tui — Live MCP Gateway manager (backed by Git-tracked gateway.yaml)

      Usage:
        mcp-tui                  Launch interactive fzf manager
        mcp-tui list             List backends in gateway.yaml
        mcp-tui add <args...>    Add a backend (passes -c $MCP_GATEWAY_CONFIG)
        mcp-tui toggle <name>    Enable/disable a backend in gateway.yaml
        mcp-tui remove <name>    Remove a backend from gateway.yaml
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
    enable = lib.mkEnableOption "Unified MCP hub via mcp-gateway + Home Manager programs.mcp";

    manageConfig = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Link `~/.config/mcp-gateway/gateway.yaml` from `configsPath` (or Frost starter template) via `mkSource`.";
    };

    package = lib.mkOption {
      type = lib.types.package;
      default = pkgs.mcp-gateway;
      description = "The mcp-gateway package to use.";
    };

    host = lib.mkOption {
      type = lib.types.str;
      default = "127.0.0.1";
      description = "Host address where mcp-gateway listens.";
    };

    port = lib.mkOption {
      type = lib.types.port;
      default = 39400;
      description = "Port where mcp-gateway listens.";
    };

    tui.enable = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Install interactive `mcp-tui` helper for live gateway.yaml management.";
    };

    directServers = lib.mkOption {
      type = lib.types.attrsOf lib.types.anything;
      default = {};
      description = "Optional additional MCP servers exposed directly via `programs.mcp.servers` alongside `gateway`.";
    };

    packages = {
      nixos.enable = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Install `mcp-nixos` on PATH for gateway.yaml.";
      };

      context7.enable = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Install `context7-mcp` on PATH for gateway.yaml.";
      };

      fetch.enable = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Install `mcp-server-fetch` on PATH for gateway.yaml.";
      };

      colab.enable = lib.mkEnableOption "Install `colab-mcp` wrapper on PATH for gateway.yaml";
      filesystem.enable = lib.mkEnableOption "Install `mcp-server-filesystem` on PATH";
      git.enable = lib.mkEnableOption "Install `mcp-server-git` on PATH";
      memory.enable = lib.mkEnableOption "Install `mcp-server-memory` on PATH";
      sequentialThinking.enable = lib.mkEnableOption "Install `mcp-server-sequential-thinking` on PATH";
      playwright.enable = lib.mkEnableOption "Install `playwright-mcp` on PATH";
      github.enable = lib.mkEnableOption "Install `github-mcp-server` on PATH";

      extra = lib.mkOption {
        type = lib.types.listOf lib.types.package;
        default = [];
        description = "Additional MCP server packages installed on PATH for gateway.yaml.";
      };
    };
  };

  config = lib.mkIf cfg.enable {
    programs.mcp = {
      enable = true;
      servers =
        {
          gateway = {
            url = "http://${cfg.host}:${toString cfg.port}/mcp";
          };
        }
        // cfg.directServers;
    };

    home.packages =
      [cfg.package]
      ++ lib.optional cfg.tui.enable mcpTuiPkg
      ++ enabledServerPackages;

    home.sessionVariables.MCP_GATEWAY_CONFIG = gatewayLivePath;

    xdg.configFile."mcp-gateway/gateway.yaml" = lib.mkIf cfg.manageConfig {
      source = config.frost.home.environment.mkSource "mcp-gateway/gateway.yaml";
    };

    systemd.user.services.mcp-gateway = {
      Unit = {
        Description = "Universal MCP Gateway (Meta-MCP Multiplexer)";
        After = ["network.target"];
      };
      Service = {
        ExecStart = "${lib.getExe cfg.package} serve --config ${gatewayLivePath}";
        Environment = ["PATH=${config.home.profileDirectory}/bin:/run/current-system/sw/bin"];
        Restart = "on-failure";
        RestartSec = 3;
      };
      Install = {
        WantedBy = ["default.target"];
      };
    };
  };
}
