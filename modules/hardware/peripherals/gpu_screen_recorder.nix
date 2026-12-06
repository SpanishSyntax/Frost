{
  config,
  lib,
  ...
}: let
  cfg = config.frost.hardware.peripherals.gpu_screen_recorder;
in {
  options.frost.hardware.peripherals.gpu_screen_recorder = {
    enable = lib.mkEnableOption "GPU Screen Recorder with KMS setcap wrappers for promptless Wayland recording";
  };

  config = lib.mkIf cfg.enable {
    programs.gpu-screen-recorder.enable = true;
  };
}
