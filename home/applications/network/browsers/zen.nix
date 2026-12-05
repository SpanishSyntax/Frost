{
  config,
  lib,
  pkgs,
  inputs,
  ...
}: let
  cfg = config.frost.home.apps.network.browsers.zen;
  xdg = config.frost.home.environment.xdg;
in {
  imports = [
    inputs.zen-browser.homeModules.twilight
  ];

  options.frost.home.apps.network.browsers.zen = {
    enable = lib.mkEnableOption "Zen browser.";
    defaultFor = lib.mkOption {
      type = lib.types.either lib.types.bool (lib.types.listOf lib.types.str);
      default = false;
      description = "Set Zen Browser as XDG default (`true` for all browser MIME types, or a list of MIME groups/types with optional `!` exclusions).";
    };
  };

  config = lib.mkIf cfg.enable {
    programs.zen-browser = {
      enable = true;
    };

    frost.home.environment.xdg.defaultApplications =
      xdg.mkMimeDefaults "zen-twilight.desktop" ["browser"] cfg.defaultFor;
  };
}
