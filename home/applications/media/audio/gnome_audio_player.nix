{
  config,
  pkgs,
  lib,
  ...
}: let
  cfg = config.frost.home.apps.media.audio.gnome_audio_player;
  xdg = config.frost.home.environment.xdg;
in {
  options.frost.home.apps.media.audio.gnome_audio_player = {
    enable = lib.mkEnableOption "Gnome audio player";
    defaultFor = lib.mkOption {
      type = lib.types.either lib.types.bool (lib.types.listOf lib.types.str);
      default = false;
      description = "Set Decibels as XDG default (`true` for audio, or a list of MIME groups/types with optional `!` exclusions).";
    };
  };

  config = lib.mkIf cfg.enable {
    home.packages = [
      pkgs.decibels
    ];

    frost.home.environment.xdg.defaultApplications =
      xdg.mkMimeDefaults "org.gnome.Decibels.desktop" ["audio"] cfg.defaultFor;
  };
}
