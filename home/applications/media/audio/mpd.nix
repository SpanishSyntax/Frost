{
  config,
  pkgs,
  lib,
  ...
}: let
  cfg = config.frost.home.apps.media.audio.mpd;
in {
  options.frost.home.apps.media.audio.mpd = {
    enable = lib.mkEnableOption "MPD + ncmpcpp Local Hi-Fi TUI Player";

    musicDir = lib.mkOption {
      type = lib.types.str;
      default = "${config.home.homeDirectory}/Music";
      description = "Local directory containing your FLAC library.";
    };
  };

  config = lib.mkIf cfg.enable {
    services.mpd = {
      enable = true;
      musicDirectory = cfg.musicDir;

      extraConfig = ''
        auto_update "yes"
        restore_paused "yes"

        audio_output {
          type "pipewire"
          name "PipeWire Hi-Fi Output"
        }

        audio_output {
          type "fifo"
          name "Visualizer Feed"
          path "/tmp/mpd.fifo"
          format "44100:16:2"
        }
      '';
    };

    programs.ncmpcpp = {
      enable = true;
      package = pkgs.ncmpcpp.override {visualizerSupport = true;};
      mpdMusicDir = cfg.musicDir;
      settings = {
        visualizer_data_source = "/tmp/mpd.fifo";
        visualizer_output_name = "Visualizer Feed";
        visualizer_in_stereo = "yes";
        visualizer_type = "spectrum";
        visualizer_look = "●▮";
        progressbar_look = "━━─";
      };
    };
  };
}
