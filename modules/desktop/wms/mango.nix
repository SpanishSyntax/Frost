{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.frost.desktop.wms.mango;
in {
  options.frost.desktop.wms.mango = {
    enable = lib.mkEnableOption "Mango (MangoWC) dynamic tiling Wayland compositor (dwl + scenefx)";

    xwayland = {
      enable = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Enable XWayland support for X11 applications under Mango.";
      };
    };
  };

  config = lib.mkIf cfg.enable {
    programs.mango = {
      enable = true;
      package = pkgs.mangowc.override {
        enableXWayland = cfg.xwayland.enable;
      };
    };

    frost.desktop.portals.xdg = {
      extraPortals = [pkgs.xdg-desktop-portal-wlr];
      sessions.mango = ["wlr"];
    };
  };
}
