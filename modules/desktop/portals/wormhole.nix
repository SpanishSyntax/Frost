{
  config,
  lib,
  pkgs,
  inputs,
  ...
}: let
  cfg = config.frost.desktop.portals.wormhole;
  pkg =
    if inputs ? wormhole
    then inputs.wormhole.packages.${pkgs.stdenv.hostPlatform.system}.default
    else null;
in {
  options.frost.desktop.portals = {
    wormhole = {
      enable = lib.mkEnableOption "Wormhole Material 3 XDG desktop portal integration";
      package = lib.mkOption {
        type = lib.types.nullOr lib.types.package;
        default = pkg;
        description = "The Wormhole package to use.";
      };
    };
  };

  config = lib.mkIf (cfg.enable && cfg.package != null) {
    environment.systemPackages = [cfg.package];

    frost.desktop.portals.xdg = {
      enable = lib.mkDefault true;
      extraPortals = [cfg.package];
      portalOrder = ["wormhole"];
      interfaceOverrides = {
        "org.freedesktop.impl.portal.ScreenCast" = "wormhole";
        "org.freedesktop.impl.portal.Screenshot" = "wormhole";
        "org.freedesktop.impl.portal.FileChooser" = "wormhole";
        "org.freedesktop.impl.portal.AppChooser" = "wormhole";
        "org.freedesktop.impl.portal.Access" = "wormhole";
        "org.freedesktop.impl.portal.DynamicLauncher" = "wormhole";
        "org.freedesktop.impl.portal.Wallpaper" = "wormhole";
      };
    };
  };
}
