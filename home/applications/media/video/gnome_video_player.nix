{
  config,
  pkgs,
  lib,
  ...
}: let
  cfg = config.frost.home.apps.media.video.gnome_video_player;
  xdg = config.frost.home.environment.xdg;
in {
  options.frost.home.apps.media.video.gnome_video_player = {
    enable = lib.mkEnableOption "Gnome video player";
    defaultFor = lib.mkOption {
      type = lib.types.either lib.types.bool (lib.types.listOf lib.types.str);
      default = false;
      description = "Set Showtime as XDG default (`true` for videos, or a list of MIME groups/types with optional `!` exclusions).";
    };
  };

  config = lib.mkIf cfg.enable {
    home.packages = [
      pkgs.showtime
    ];

    frost.home.environment.xdg.defaultApplications =
      xdg.mkMimeDefaults "org.gnome.Showtime.desktop" ["video"] cfg.defaultFor;
  };
}
