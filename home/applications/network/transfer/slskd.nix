{
  config,
  pkgs,
  lib,
  ...
}: let
  cfg = config.frost.home.apps.network.transfer.slskd;
  appDir = "${config.xdg.dataHome}/slskd";
  configFile = "${config.xdg.configHome}/slskd/slskd.yml";

  # Lightweight MCP launcher wrapper for slskd (uses cached nodejs/npx)
  slskd-mcp = pkgs.writeShellApplication {
    name = "slskd-mcp";
    runtimeInputs = [pkgs.nodejs];
    text = ''
      export SLSKD_URL="''${SLSKD_URL:-http://127.0.0.1:${toString cfg.port}}"
      ${lib.optionalString (cfg.sopsFile != null) ''
        if [ -r "${config.sops.secrets.slskd.path}" ]; then
          set -a
          # shellcheck disable=SC1091
          . "${config.sops.secrets.slskd.path}"
          set +a
        fi
      ''}
      exec npx -y @abl030/slskd-mcp "$@"
    '';
  };
in {
  options.frost.home.apps.network.transfer.slskd = {
    enable = lib.mkEnableOption "slskd Soulseek Daemon";

    downloadDir = lib.mkOption {
      type = lib.types.str;
      default = "${config.home.homeDirectory}/Music/Soulseek";
      description = "Directory where slskd saves downloaded FLACs.";
    };

    port = lib.mkOption {
      type = lib.types.port;
      default = 5030;
      description = "Web UI and API port for slskd.";
    };

    enableMcp = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Install the slskd-mcp wrapper binary.";
    };

    manageConfig = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = ''
        Whether Home Manager should link `~/.config/slskd` from `configsPath` via `mkSource`
        and pass `~/.config/slskd/slskd.yml` to `slskd`. Keep credentials out of `slskd.yml`
        and supply them via `sopsFile`.
      '';
    };

    sopsFile = lib.mkOption {
      type = lib.types.nullOr lib.types.path;
      default = null;
      description = ''
        SOPS YAML file containing a `slskd` key with KEY=VALUE environment lines
        (e.g. `SLSKD_SLSK_USERNAME`, `SLSKD_SLSK_PASSWORD`, `SLSKD_USERNAME`,
        `SLSKD_PASSWORD`, `SLSKD_API_KEY`).
      '';
    };

    systemd = {
      enable = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Whether to run slskd via a systemd user service.";
      };
    };
  };

  config = lib.mkIf cfg.enable {
    home.packages =
      [
        pkgs.slskd
      ]
      ++ lib.optional cfg.enableMcp slskd-mcp;

    xdg.configFile."slskd" = lib.mkIf cfg.manageConfig {
      source = config.frost.home.environment.mkSource "slskd";
      recursive = true;
    };

    sops.secrets.slskd = lib.mkIf (cfg.sopsFile != null) {
      sopsFile = cfg.sopsFile;
      format = "yaml";
    };

    systemd.user.services.slskd = lib.mkIf cfg.systemd.enable {
      Unit = {
        Description = "slskd Soulseek Client";
        After =
          ["network-online.target"]
          ++ lib.optional (cfg.sopsFile != null) "sops-nix.service";
        Wants =
          ["network-online.target"]
          ++ lib.optional (cfg.sopsFile != null) "sops-nix.service";
      };
      Service =
        {
          ExecStartPre = "${pkgs.coreutils}/bin/mkdir -p ${lib.escapeShellArg appDir} ${lib.escapeShellArg cfg.downloadDir}";
          ExecStart =
            "${pkgs.slskd}/bin/slskd --app-dir ${lib.escapeShellArg appDir}"
            + lib.optionalString cfg.manageConfig " --config ${lib.escapeShellArg configFile}";
          Environment = [
            "DOTNET_USE_POLLING_FILE_WATCHER=1"
            "SLSKD_HTTP_PORT=${toString cfg.port}"
            "SLSKD_DOWNLOADS_DIR=${cfg.downloadDir}"
          ];
          Restart = "on-failure";
          RestartSec = "5s";
        }
        // lib.optionalAttrs (cfg.sopsFile != null) {
          EnvironmentFile = config.sops.secrets.slskd.path;
        };
      Install.WantedBy = ["default.target"];
    };
  };
}
