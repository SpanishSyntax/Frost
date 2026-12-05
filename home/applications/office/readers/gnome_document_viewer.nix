{
  config,
  pkgs,
  lib,
  ...
}: let
  cfg = config.frost.home.apps.office.readers.gnome_document_viewer;
  xdg = config.frost.home.environment.xdg;
in {
  options.frost.home.apps.office.readers.gnome_document_viewer = {
    enable = lib.mkEnableOption "Gnome PDF viewer";
    defaultFor = lib.mkOption {
      type = lib.types.either lib.types.bool (lib.types.listOf lib.types.str);
      default = false;
      description = "Set GNOME Papers as XDG default (`true` for PDFs, or a list of MIME groups/types with optional `!` exclusions).";
    };
  };

  config = lib.mkIf cfg.enable {
    home.packages = [
      pkgs.papers
    ];

    frost.home.environment.xdg.defaultApplications =
      xdg.mkMimeDefaults "org.gnome.Papers.desktop" ["pdf"] cfg.defaultFor;
  };
}
