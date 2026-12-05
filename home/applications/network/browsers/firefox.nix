{
  config,
  pkgs,
  lib,
  ...
}: let
  cfg = config.frost.home.apps.network.browsers.firefox;
  xdg = config.frost.home.environment.xdg;
in {
  options.frost.home.apps.network.browsers.firefox = {
    enable = lib.mkEnableOption "Firefox Browser";
    defaultFor = lib.mkOption {
      type = lib.types.either lib.types.bool (lib.types.listOf lib.types.str);
      default = false;
      description = "Set Firefox as XDG default (`true` for all browser MIME types, or a list of MIME groups/types with optional `!` exclusions).";
    };
  };

  config = lib.mkIf cfg.enable {
    programs.firefox = {
      enable = true;
    };

    frost.home.environment.xdg.defaultApplications =
      xdg.mkMimeDefaults "firefox.desktop" ["browser"] cfg.defaultFor;
  };
}
