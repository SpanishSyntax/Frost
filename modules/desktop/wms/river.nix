{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.frost.desktop.wms.river;
in {
  options.frost.desktop.wms.river = {
    enable = lib.mkEnableOption "River dynamic tiling Wayland compositor";
  };

  config = lib.mkIf cfg.enable {
    programs.river-classic.enable = true;

    frost.desktop.portals.xdg = {
      extraPortals = [pkgs.xdg-desktop-portal-wlr];
      sessions.river = ["wlr"];
    };
  };
}
