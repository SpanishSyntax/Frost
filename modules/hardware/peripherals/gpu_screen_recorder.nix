{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.frost.hardware.peripherals.gpu_screen_recorder;
in {
  options.frost.hardware.peripherals.gpu_screen_recorder = {
    enable = lib.mkEnableOption "GPU Screen Recorder with KMS setcap wrappers for promptless Wayland recording";
  };

  config = lib.mkIf cfg.enable {
    programs.gpu-screen-recorder.enable = true;

    hardware.graphics = {
      enable = true;
      extraPackages = with pkgs; [
        intel-media-driver # Broadwell (2014) and newer Intel GPUs (iHD)
        intel-vaapi-driver # Older Intel GPUs fallback (i965)
        libvdpau-va-gl # X11 fallback
      ];
    };
  };
}
