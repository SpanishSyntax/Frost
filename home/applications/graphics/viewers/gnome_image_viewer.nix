{
  config,
  pkgs,
  lib,
  ...
}: let
  cfg = config.frost.home.apps.graphics.viewers.gnome_image_viewer;
  xdg = config.frost.home.environment.xdg;
in {
  options.frost.home.apps.graphics.viewers.gnome_image_viewer = {
    enable = lib.mkEnableOption "Gnome image viewer";
    defaultFor = lib.mkOption {
      type = lib.types.either lib.types.bool (lib.types.listOf lib.types.str);
      default = false;
      description = "Set Loupe as XDG default (`true` for images, or a list of MIME groups/types with optional `!` exclusions).";
    };
  };

  config = lib.mkIf cfg.enable {
    home.packages = [
      pkgs.loupe
    ];

    frost.home.environment.xdg.defaultApplications =
      xdg.mkMimeDefaults "org.gnome.Loupe.desktop" ["image"] cfg.defaultFor;
  };
}
