{
  config,
  pkgs,
  lib,
  ...
}: let
  cfg = config.frost.home.apps.development.editors.zed;
  xdg = config.frost.home.environment.xdg;
in {
  options.frost.home.apps.development.editors.zed = {
    enable = lib.mkEnableOption "Zed editor";
    defaultFor = lib.mkOption {
      type = lib.types.either lib.types.bool (lib.types.listOf lib.types.str);
      default = false;
      description = "Set Zed as XDG default (`true` for all text/code formats, or a list of MIME groups/types with optional `!` exclusions).";
    };
  };

  config = lib.mkIf cfg.enable {
    home.packages = [
      pkgs.zed-editor-fhs
    ];

    home.sessionVariables = lib.mkIf (cfg.defaultFor != false && cfg.defaultFor != []) {
      VISUAL = "zeditor";
    };

    frost.home.environment.xdg.defaultApplications =
      xdg.mkMimeDefaults "dev.zed.Zed.desktop" ["text"] cfg.defaultFor;
  };
}
