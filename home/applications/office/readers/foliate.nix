{
  config,
  pkgs,
  lib,
  ...
}: let
  cfg = config.frost.home.apps.office.readers.foliate;
  xdg = config.frost.home.environment.xdg;
in {
  options.frost.home.apps.office.readers.foliate = {
    enable = lib.mkEnableOption "Epub reader";
    defaultFor = lib.mkOption {
      type = lib.types.either lib.types.bool (lib.types.listOf lib.types.str);
      default = false;
      description = "Set Foliate as XDG default (`true` for ebooks, or a list of MIME groups/types with optional `!` exclusions).";
    };
  };

  config = lib.mkIf cfg.enable {
    home.packages = [
      pkgs.foliate
    ];

    frost.home.environment.xdg.defaultApplications =
      xdg.mkMimeDefaults "com.github.johnfactotum.Foliate.desktop" ["ebook"] cfg.defaultFor;
  };
}
