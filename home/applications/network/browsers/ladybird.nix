{
  config,
  pkgs,
  lib,
  ...
}: let
  cfg = config.frost.home.apps.network.browsers.ladybird;
  xdg = config.frost.home.environment.xdg;
in {
  options.frost.home.apps.network.browsers.ladybird = {
    enable = lib.mkEnableOption "Ladybird browser";
    defaultFor = lib.mkOption {
      type = lib.types.either lib.types.bool (lib.types.listOf lib.types.str);
      default = false;
      description = "Set Ladybird as XDG default (`true` for all browser MIME types, or a list of MIME groups/types with optional `!` exclusions).";
    };
  };

  config = lib.mkIf cfg.enable {
    home.packages = [
      pkgs.ladybird
    ];

    frost.home.environment.xdg.defaultApplications =
      xdg.mkMimeDefaults "org.ladybird.Ladybird.desktop" ["browser"] cfg.defaultFor;
  };
}
