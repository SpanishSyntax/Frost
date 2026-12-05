{
  config,
  pkgs,
  lib,
  ...
}: let
  cfg = config.frost.home.apps.system.desktop.thunar;
  xdg = config.frost.home.environment.xdg;
in {
  options.frost.home.apps.system.desktop.thunar = {
    enable = lib.mkEnableOption "thunar";
    defaultFor = lib.mkOption {
      type = lib.types.either lib.types.bool (lib.types.listOf lib.types.str);
      default = false;
      description = "Set Thunar as XDG default (`true` for directories, or a list of MIME groups/types with optional `!` exclusions).";
    };
  };

  config = lib.mkIf cfg.enable {
    home.packages = [
      pkgs.thunar
      pkgs.thunar-archive-plugin
      pkgs.thunar-volman
    ];

    frost.home.environment.xdg.defaultApplications =
      xdg.mkMimeDefaults "thunar.desktop" ["fileManager"] cfg.defaultFor;
  };
}
