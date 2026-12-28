{
  config,
  lib,
  ...
}: let
  cfg = config.frost.network.remote.kde_connect;
in {
  options.frost.network.remote.kde_connect = {
    enable = lib.mkEnableOption "kde connect for phone pairing.";
    openFirewall = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Whether to open KDE Connect port ranges (1714-1764) in the firewall.";
    };
  };

  config = lib.mkIf cfg.enable {
    programs.kdeconnect = {
      enable = true;
      openFirewall = cfg.openFirewall;
    };
  };
}
