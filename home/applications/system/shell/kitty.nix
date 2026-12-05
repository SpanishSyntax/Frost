{
  config,
  pkgs,
  lib,
  ...
}: let
  cfg = config.frost.home.apps.system.shell.kitty;
  xdg = config.frost.home.environment.xdg;
in {
  options.frost.home.apps.system.shell.kitty = {
    enable = lib.mkEnableOption "Kitty terminal";
    defaultFor = lib.mkOption {
      type = lib.types.either lib.types.bool (lib.types.listOf lib.types.str);
      default = false;
      description = "Set Kitty as XDG default (`true` for terminal MIME types and `$TERMINAL`, or a list of MIME groups/types with optional `!` exclusions).";
    };
  };

  config = lib.mkIf cfg.enable {
    home.packages = [
      pkgs.kitty
    ];
    home.sessionVariables = lib.mkIf (cfg.defaultFor != false && cfg.defaultFor != []) {
      TERMINAL = "kitty";
    };
    frost.home.environment.xdg.defaultApplications =
      xdg.mkMimeDefaults "kitty.desktop" ["terminal"] cfg.defaultFor;
    programs.kitty = {
      enable = true;
      shellIntegration.enableZshIntegration = true;
      settings = {
        background_opacity = 0.75;
        scrollback_lines = 10000;
        enable_audio_bell = false;
        update_check_interval = 0;
      };
      font = {
        package = pkgs.nerd-fonts._0xproto;
        name = "0xProto Nerd Font Mono";
        size = 12;
      };
    };
  };
}
