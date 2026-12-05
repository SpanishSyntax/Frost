{
  config,
  pkgs,
  lib,
  ...
}: let
  cfg = config.frost.home.apps.development.editors.vscode;
  xdg = config.frost.home.environment.xdg;
in {
  options.frost.home.apps.development.editors.vscode = {
    enable = lib.mkEnableOption "Vscode";
    defaultFor = lib.mkOption {
      type = lib.types.either lib.types.bool (lib.types.listOf lib.types.str);
      default = false;
      description = "Set VS Code as XDG default (`true` for all text/code formats, or a list of MIME groups/types with optional `!` exclusions).";
    };
  };

  config = lib.mkIf cfg.enable {
    home.packages = [
      pkgs.vscode
    ];

    home.sessionVariables = lib.mkIf (cfg.defaultFor != false && cfg.defaultFor != []) {
      VISUAL = "code";
    };

    frost.home.environment.xdg.defaultApplications =
      xdg.mkMimeDefaults "code.desktop" ["text"] cfg.defaultFor;
  };
}
