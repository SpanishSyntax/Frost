{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.frost.home.environment.notifications;
in {
  options.frost.home.environment.notifications = {
    enable = lib.mkEnableOption "FreeDesktop notification CLI utilities (libnotify / notify-send)";
  };

  config = lib.mkIf cfg.enable {
    home.packages = [
      pkgs.libnotify
    ];
  };
}
