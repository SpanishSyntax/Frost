{
  config,
  lib,
  pkgs,
  inputs,
  ...
}: let
  cfg = config.frost.home.apps.system.desktop.atlas;
  xdg = config.frost.home.environment.xdg;
  pkg =
    if inputs ? atlas
    then inputs.atlas.packages.${pkgs.stdenv.hostPlatform.system}.default
    else pkgs.writeShellScriptBin "atlas" "echo 'atlas input missing'; exit 1";
in {
  options.frost.home.apps.system.desktop.atlas = {
    enable = lib.mkEnableOption "Atlas Material Design 3 file manager";
    package = lib.mkOption {
      type = lib.types.package;
      default = pkg;
      description = "The Atlas package to use.";
    };
    defaultFor = lib.mkOption {
      type = lib.types.either lib.types.bool (lib.types.listOf lib.types.str);
      default = false;
      description = "Set Atlas as XDG default (`true` for directories, or a list of MIME groups/types with optional `!` exclusions).";
    };
  };

  config = lib.mkIf cfg.enable {
    home.packages = [cfg.package];

    frost.home.environment.xdg.defaultApplications =
      xdg.mkMimeDefaults "atlas.desktop" ["fileManager"] cfg.defaultFor;
  };
}
