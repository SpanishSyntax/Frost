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
  };

  config = lib.mkIf cfg.enable {
    services.pipewire = {
      enable = true;
      wireplumber.enable = true;

      alsa.enable = cfg.alsa.enable;
      alsa.support32Bit = true;

      pulse.enable = cfg.pulse.enable;
    };

    environment.systemPackages = lib.mkIf cfg.jack.enable [pkgs.pipewire.jack];
  };
}
