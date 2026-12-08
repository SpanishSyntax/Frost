{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.frost.hardware.audio.pipewire;
in {
  options.frost.hardware.audio.pipewire = {
    enable = lib.mkEnableOption "PipeWire audio daemon";
    alsa.enable = lib.mkEnableOption "Enable ALSA PipeWire support.";
    pulse.enable = lib.mkEnableOption "Enable PulseAudio PipeWire support.";
    jack.enable = lib.mkEnableOption "Enable JACK PipeWire support (via `pw-jack` wrapper).";

    clock = {
      rate = lib.mkOption {
        type = lib.types.int;
        default = 48000;
        description = "Default PipeWire graph clock sample rate (Hz).";
      };

      allowedRates = lib.mkOption {
        type = lib.types.listOf lib.types.int;
        default = [48000];
        example = [44100 48000 88200 96000 176400 192000];
        description = "Allowed dynamic sample rates (Hz) for native hi-res playback without resampling.";
      };
    };
  };

  config = lib.mkIf cfg.enable {
    security.rtkit.enable = true;

    services.pipewire = {
      enable = true;
      wireplumber.enable = true;

      alsa.enable = cfg.alsa.enable;
      alsa.support32Bit = true;

      pulse.enable = cfg.pulse.enable;

      extraConfig.pipewire."10-clock-rate" = {
        "context.properties" = {
          "default.clock.rate" = cfg.clock.rate;
          "default.clock.allowed-rates" = cfg.clock.allowedRates;
        };
      };
    };

    environment.systemPackages = lib.mkIf cfg.jack.enable [pkgs.pipewire.jack];
  };
}
