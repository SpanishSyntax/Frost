{
  config,
  lib,
  pkgs,
  inputs,
  wrapBin,
  ...
}: let
  cfg = config.frost.home.apps.system.desktop.compass;
  xdg = config.frost.home.environment.xdg;
  pkg =
    if inputs ? compass
    then inputs.compass.packages.${pkgs.stdenv.hostPlatform.system}.default
    else pkgs.writeShellScriptBin "atlas" "echo 'compass input missing'; exit 1";
in {
  options.frost.home.apps.system.desktop.compass = {
    enable = lib.mkEnableOption "Compass Material Design 3 file manager (Atlas)";
    package = lib.mkOption {
      type = lib.types.package;
      default = pkg;
      description = "The Compass package to use.";
    };
    defaultFor = lib.mkOption {
      type = lib.types.either lib.types.bool (lib.types.listOf lib.types.str);
      default = false;
      description = "Set Compass as XDG default (`true` for directories, or a list of MIME groups/types with optional `!` exclusions).";
    };
  };

  config = lib.mkIf cfg.enable {
    home.packages = [
      (wrapBin pkgs {
        pkg = cfg.package;
        name = "compass";
        target = "atlas";
        displayName = "Compass";
      })
    ];

    frost.home.environment.xdg.defaultApplications =
      xdg.mkMimeDefaults "compass.desktop" ["fileManager"] cfg.defaultFor;
  };
}
