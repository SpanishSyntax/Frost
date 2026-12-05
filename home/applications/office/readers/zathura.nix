{
  config,
  pkgs,
  lib,
  ...
}: let
  cfg = config.frost.home.apps.office.readers.zathura;
  xdg = config.frost.home.environment.xdg;
in {
  options.frost.home.apps.office.readers.zathura = {
    enable = lib.mkEnableOption "Zathura document viewer";
    defaultFor = lib.mkOption {
      type = lib.types.either lib.types.bool (lib.types.listOf lib.types.str);
      default = false;
      description = "Set Zathura as XDG default (`true` for PDFs, or a list of MIME groups/types with optional `!` exclusions).";
    };
  };

  config = lib.mkIf cfg.enable {
    home.packages = [
      pkgs.zathura
    ];

    frost.home.environment.xdg.defaultApplications =
      xdg.mkMimeDefaults "org.pwmt.zathura.desktop" ["pdf"] cfg.defaultFor;
  };
}
