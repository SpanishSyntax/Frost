{
  config,
  pkgs,
  lib,
  ...
}: let
  cfg = config.frost.home.apps.system.desktop.gnome_files;
  xdg = config.frost.home.environment.xdg;
in {
  options.frost.home.apps.system.desktop.gnome_files = {
    enable = lib.mkEnableOption "Gnome files";
    defaultFor = lib.mkOption {
      type = lib.types.either lib.types.bool (lib.types.listOf lib.types.str);
      default = false;
      description = "Set GNOME Files (Nautilus) as XDG default (`true` for directories, or a list of MIME groups/types with optional `!` exclusions).";
    };
  };

  config = lib.mkIf cfg.enable {
    home.packages = [
      pkgs.nautilus
    ];

    frost.home.environment.xdg.defaultApplications =
      xdg.mkMimeDefaults "org.gnome.Nautilus.desktop" ["fileManager"] cfg.defaultFor;
  };
}
