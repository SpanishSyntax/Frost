{
  config,
  lib,
  ...
}: let
  cfg = config.frost.virtualization.stacks.jellyfin;
in {
  options.frost.virtualization.stacks.jellyfin = {
    enable = lib.mkEnableOption "Jellyfin";
    publishedServerUrl = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      description = "The published server URL for Jellyfin (optional override).";
    };
    sopsFile = lib.mkOption {
      type = lib.types.nullOr lib.types.path;
      default = null;
      description = "SOPS file containing jellyfin-url secret.";
    };
    port = lib.mkOption {
      type = lib.types.port;
      default = 8096;
      description = "Host HTTP port for Jellyfin.";
    };
    openFirewall = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Whether to open the Jellyfin port in the firewall.";
    };
    configDir = lib.mkOption {
      type = lib.types.str;
      default = "/mnt/services/jellyfin/config";
      description = "Host path bind-mounted to /config inside the Jellyfin container (SQLite DB, metadata, settings).";
    };
    cacheDir = lib.mkOption {
      type = lib.types.str;
      default = "/mnt/services/jellyfin/cache";
      description = "Host path bind-mounted to /cache inside the Jellyfin container.";
    };
    mediaDir = lib.mkOption {
      type = lib.types.str;
      default = "/mnt/services/jellyfin/media";
      description = "Host path bind-mounted to /media inside the Jellyfin container.";
    };
    extraMediaDir = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = "/mnt/services/jellyfin/media2";
      description = "Optional secondary read-only media path bind-mounted to /media2.";
    };
    fontsDir = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = "/mnt/services/jellyfin/fonts";
      description = "Optional custom fonts directory bind-mounted read-only to /usr/local/share/fonts/custom.";
    };
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = config.frost.virtualization.containers.oci.enable;
        message = "frost.oci.jellyfin requires frost.virtualization.containers.oci.enable = true;";
      }
    ];

    networking.firewall.allowedTCPPorts = lib.mkIf cfg.openFirewall [cfg.port];

    sops.secrets.jellyfin-url = lib.mkIf (cfg.sopsFile != null && cfg.publishedServerUrl == null) {
      sopsFile = cfg.sopsFile;
      format = "yaml";
    };

    sops.templates."jellyfin.env" = lib.mkIf (cfg.sopsFile != null && cfg.publishedServerUrl == null) {
      content = ''
        JELLYFIN_PublishedServerUrl=${config.sops.placeholder.jellyfin-url}
      '';
    };

    virtualisation.oci-containers.containers.jellyfin = {
      image = "docker.io/jellyfin/jellyfin:latest";
      autoStart = true;
      autoRemoveOnStop = false;
      environmentFiles = lib.optionals (cfg.sopsFile != null && cfg.publishedServerUrl == null) [
        config.sops.templates."jellyfin.env".path
      ];
      ports = [
        "${toString cfg.port}:8096/tcp"
        "7359:7359/udp"
      ];
      environment = lib.optionalAttrs (cfg.publishedServerUrl != null) {
        JELLYFIN_PublishedServerUrl = cfg.publishedServerUrl;
      };
      volumes =
        [
          "${cfg.configDir}:/config"
          "${cfg.cacheDir}:/cache"
          "${cfg.mediaDir}:/media"
        ]
        ++ lib.optionals (cfg.extraMediaDir != null) [
          "${cfg.extraMediaDir}:/media2:ro"
        ]
        ++ lib.optionals (cfg.fontsDir != null) [
          "${cfg.fontsDir}:/usr/local/share/fonts/custom:ro"
        ];
      extraOptions = [
        "--restart=unless-stopped"
      ];
    };
  };
}
