{
  config,
  pkgs,
  lib,
  ...
}: let
  cfg = config.frost.home.apps.network.transfer.aria2;
  system = pkgs.stdenv.hostPlatform.system;
  keyValueFormat = pkgs.formats.keyValue {};

  tidefetchSources = {
    x86_64-linux = {
      url = "https://github.com/Thre4dripper/tidefetch/releases/download/v0.1.1/tidefetch_linux_amd64.tar.gz";
      hash = "sha256-UMrzuDJrnvPa1zZEne7rPyj8JE3eJIuB+1KLc9RWTBo=";
    };
    aarch64-linux = {
      url = "https://github.com/Thre4dripper/tidefetch/releases/download/v0.1.1/tidefetch_linux_arm64.tar.gz";
      hash = "sha256-KAmHaFexcxNkW4yQlmVd0O0+QFGr0LLQHvHS3ompECw=";
    };
  };

  tidefetchPkg = pkgs.stdenvNoCC.mkDerivation {
    pname = "tidefetch";
    version = "0.1.1";

    src = pkgs.fetchurl (
      tidefetchSources.${system}
      or (throw "tidefetch: unsupported system ${system}")
    );

    sourceRoot = ".";
    dontConfigure = true;
    dontBuild = true;

    installPhase = ''
      runHook preInstall
      install -Dm755 tidefetch "$out/bin/tidefetch"
      runHook postInstall
    '';

    meta = {
      description = "Keyboard-first terminal UI and self-hosted web UI for aria2";
      homepage = "https://github.com/Thre4dripper/tidefetch";
      license = lib.licenses.mit;
      mainProgram = "tidefetch";
      platforms = ["x86_64-linux" "aarch64-linux"];
    };
  };

  aria2tPkg = pkgs.stdenv.mkDerivation {
    pname = "aria2t";
    version = "0-unstable-2026";

    src = pkgs.fetchFromGitHub {
      owner = "zsugabubus";
      repo = "aria2t";
      rev = "5666e9bbe0ea5eebf0f2acfef06217c2fa1206b4";
      hash = "sha256-cvffoDwNfrzDu1qpNc7SBiVlh+7/0rhJpmJRhdJt2b4=";
    };

    nativeBuildInputs = [
      pkgs.meson
      pkgs.ninja
      pkgs.pkg-config
      pkgs.gperf
      pkgs.makeWrapper
    ];

    buildInputs = [
      pkgs.ncurses
    ];

    postPatch = ''
      patchShebangs keys.gen manpage.gen
      substituteInPlace meson.build \
        --replace-fail "run_command(
		'git describe --always --tags --dirty --match v*'.split(' ')
	).stdout().strip()" "'0-unstable'"
    '';

    postFixup = ''
      wrapProgram "$out/bin/aria2t" \
        --set-default ARIA_RPC_PORT "${toString cfg.port}"
    '';

    meta = {
      description = "Minimal ncurses TUI for aria2c with Vim-like keybindings";
      homepage = "https://github.com/zsugabubus/aria2t";
      license = lib.licenses.gpl3Plus;
      mainProgram = "aria2t";
      platforms = lib.platforms.linux;
    };
  };

  listpickPkg = pkgs.python3Packages.buildPythonPackage {
    pname = "listpick";
    version = "0.1.18.2";
    pyproject = true;

    src = pkgs.fetchFromGitHub {
      owner = "grimandgreedy";
      repo = "listpick";
      rev = "b20969035ced777cd2ccba8ae5882fef8738d57c";
      hash = "sha256-LJRW1yPMO/h8XybAffr0vk9YHTt0wGfRG9igHHzsosw=";
    };

    build-system = [pkgs.python3Packages.setuptools];

    dependencies = with pkgs.python3Packages; [
      wcwidth
      pyperclip
      toml
      dill
    ];

    doCheck = false;
  };

  aria2tuiPkg = pkgs.python3Packages.buildPythonApplication {
    pname = "aria2tui";
    version = "0.1.13.5";
    pyproject = true;

    src = pkgs.fetchFromGitHub {
      owner = "grimandgreedy";
      repo = "aria2tui";
      rev = "d471f67b92593800debbcc14c8c5a8d7c7a6cda5";
      hash = "sha256-RM6FSkLhr3vCD5a5/4vWvvTDFk5+pXjHU71SM4Vmsi8=";
    };

    build-system = [pkgs.python3Packages.setuptools];

    dependencies = with pkgs.python3Packages; [
      plotille
      requests
      tabulate
      toml
      numpy
      listpickPkg
    ];

    postPatch = ''
      substituteInPlace setup.py \
        --replace-fail '"listpick == 0.1.18.1",' '"listpick",' \
        --replace-fail "('~/.config/aria2tui', ['src/aria2tui/data/config.toml'])," ""
    '';

    doCheck = false;

    meta = {
      description = "Python TUI frontend for the aria2c download manager";
      homepage = "https://github.com/grimandgreedy/aria2tui";
      license = lib.licenses.mit;
      mainProgram = "aria2tui";
      platforms = lib.platforms.unix;
    };
  };

  usesTidefetch = cfg.client == "tidefetch" || (cfg.webUi.enable && cfg.webUi.client == "tidefetch");
  tidefetchConfigPath = "${config.xdg.configHome}/tidefetch/config.json";
  aria2RpcWsUrl = "ws://127.0.0.1:${toString cfg.port}/jsonrpc";
in {
  options.frost.home.apps.network.transfer.aria2 = {
    enable = lib.mkEnableOption "Aria2 download daemon and clients";

    port = lib.mkOption {
      type = lib.types.port;
      default = 6800;
      description = "JSON-RPC listen port for the aria2c user daemon.";
    };

    downloadDir = lib.mkOption {
      type = lib.types.str;
      default = "${config.home.homeDirectory}/Downloads";
      description = "Default download directory for aria2c and clients.";
    };

    noSeed = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Disable BitTorrent seeding after downloads finish (sets seed-time = 0).";
    };

    settings = lib.mkOption {
      inherit (keyValueFormat) type;
      default = {};
      description = "Additional settings merged into programs.aria2.settings.";
    };

    cli = {
      enable = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Install and configure aria2p CLI for scripting and terminal queries.";
      };
    };

    client = lib.mkOption {
      type = lib.types.enum ["tidefetch" "aria2t" "aria2tui" "none"];
      default = "tidefetch";
      description = "Interactive TUI client for the aria2c RPC daemon.";
    };

    webUi = {
      enable = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = "Enable a browser-based Web UI for aria2c.";
      };

      client = lib.mkOption {
        type = lib.types.enum ["tidefetch" "ariang" "ariang-native"];
        default = "tidefetch";
        description = ''
          Web UI frontend to use when `webUi.enable` is true:
          - `tidefetch`: runs `tidefetch serve` as a systemd user service (embedded Svelte UI + server-side RPC).
          - `ariang`: serves AriaNg static files locally via darkhttpd (and installs the `ariang` launcher).
          - `ariang-native`: installs the standalone AriaNg Native desktop app (no background HTTP server).
        '';
      };

      host = lib.mkOption {
        type = lib.types.str;
        default = "127.0.0.1";
        description = "Listen address for the Web UI service (`tidefetch` / `ariang`).";
      };

      port = lib.mkOption {
        type = lib.types.port;
        default = 8210;
        description = "Listen port for the Web UI service (`tidefetch` / `ariang`).";
      };

      noAuth = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Pass `-no-auth` to `tidefetch serve` (safe on loopback 127.0.0.1; set false and configure `passwordFile` for LAN/remote access).";
      };

      passwordFile = lib.mkOption {
        type = lib.types.nullOr lib.types.path;
        default = null;
        description = "Optional path to a secret file (e.g. sops-nix secret) passed to `tidefetch serve` via `TIDEFETCH_PASSWORD_FILE`.";
      };
    };
  };

  config = lib.mkIf cfg.enable (lib.mkMerge [
    {
      programs.aria2 = {
        enable = true;
        systemd.enable = true;
        settings =
          {
            enable-rpc = true;
            rpc-listen-port = cfg.port;
            dir = cfg.downloadDir;
            continue = true;
          }
          // lib.optionalAttrs cfg.noSeed {
            seed-time = 0;
          }
          // lib.optionalAttrs (cfg.webUi.enable && cfg.webUi.client != "tidefetch") {
            rpc-allow-origin-all = true;
          }
          // cfg.settings;
      };

      programs.aria2p = lib.mkIf cfg.cli.enable {
        enable = true;
        settings = {
          host = "http://localhost";
          port = cfg.port;
        };
      };

      home.packages =
        lib.optional usesTidefetch tidefetchPkg
        ++ lib.optional (cfg.client == "aria2t") aria2tPkg
        ++ lib.optional (cfg.client == "aria2tui") aria2tuiPkg
        ++ lib.optional (cfg.webUi.enable && cfg.webUi.client == "ariang") pkgs.ariang
        ++ lib.optional (cfg.webUi.enable && cfg.webUi.client == "ariang-native") pkgs.ariang-native;
    }

    (lib.mkIf usesTidefetch {
      # Keep tidefetch's config.json writable so in-app preferences and password
      # hashes persist, while keeping RPC/daemon/web endpoints synced with Nix.
      home.activation.tidefetchConfig = lib.hm.dag.entryAfter ["writeBoundary"] ''
        cfg_file=${lib.escapeShellArg tidefetchConfigPath}
        run mkdir -p "$(dirname "$cfg_file")"
        if [ -f "$cfg_file" ] && [ ! -L "$cfg_file" ]; then
          tmp="$(mktemp)"
          ${pkgs.jq}/bin/jq \
            --arg rpc_url ${lib.escapeShellArg aria2RpcWsUrl} \
            --arg dl_dir ${lib.escapeShellArg cfg.downloadDir} \
            --arg web_host ${lib.escapeShellArg cfg.webUi.host} \
            --argjson web_port ${toString cfg.webUi.port} \
            '.rpc_url = $rpc_url | .secret = "" | .auto_spawn = false | .download_dir = $dl_dir | .web_host = $web_host | .web_port = $web_port' \
            "$cfg_file" > "$tmp"
          run install -m 600 "$tmp" "$cfg_file"
          rm -f "$tmp"
        else
          tmp="$(mktemp)"
          ${pkgs.jq}/bin/jq -n \
            --arg rpc_url ${lib.escapeShellArg aria2RpcWsUrl} \
            --arg dl_dir ${lib.escapeShellArg cfg.downloadDir} \
            --arg web_host ${lib.escapeShellArg cfg.webUi.host} \
            --argjson web_port ${toString cfg.webUi.port} \
            '{
              rpc_url: $rpc_url,
              secret: "",
              auto_spawn: false,
              download_dir: $dl_dir,
              poll_ms: 700,
              history_limit: 2000,
              theme: "surge",
              sidebar: true,
              compact_rows: false,
              confirm_remove: true,
              default_split: "16",
              default_max_conn: "16",
              web_host: $web_host,
              web_port: $web_port
            }' > "$tmp"
          run install -m 600 "$tmp" "$cfg_file"
          rm -f "$tmp"
        fi
      '';
    })

    (lib.mkIf (cfg.webUi.enable && cfg.webUi.client == "tidefetch") {
      systemd.user.services.aria2-webui = {
        Unit = {
          Description = "Aria2 Web UI (Tidefetch)";
          After = ["aria2.service" "network-online.target"];
          Wants = ["aria2.service" "network-online.target"];
        };
        Service =
          {
            ExecStart = lib.concatStringsSep " " (
              [
                "${tidefetchPkg}/bin/tidefetch"
                "serve"
                "-host"
                (lib.escapeShellArg cfg.webUi.host)
                "-port"
                (toString cfg.webUi.port)
                "-url"
                (lib.escapeShellArg aria2RpcWsUrl)
                "-dir"
                (lib.escapeShellArg cfg.downloadDir)
                "-no-spawn"
              ]
              ++ lib.optional cfg.webUi.noAuth "-no-auth"
            );
            Restart = "on-failure";
            RestartSec = "5s";
          }
          // lib.optionalAttrs (cfg.webUi.passwordFile != null) {
            Environment = ["TIDEFETCH_PASSWORD_FILE=${toString cfg.webUi.passwordFile}"];
          };
        Install.WantedBy = ["default.target"];
      };
    })

    (lib.mkIf (cfg.webUi.enable && cfg.webUi.client == "ariang") {
      systemd.user.services.aria2-webui = {
        Unit = {
          Description = "Aria2 Web UI (AriaNg)";
          After = ["aria2.service" "network-online.target"];
          Wants = ["aria2.service" "network-online.target"];
        };
        Service = {
          ExecStart = "${pkgs.darkhttpd}/bin/darkhttpd ${pkgs.ariang}/share/ariang --addr ${lib.escapeShellArg cfg.webUi.host} --port ${toString cfg.webUi.port} --no-listing";
          Restart = "on-failure";
          RestartSec = "5s";
        };
        Install.WantedBy = ["default.target"];
      };
    })
  ]);
}
