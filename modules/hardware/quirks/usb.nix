{
  config,
  lib,
  ...
}: let
  cfg = config.frost.hardware.quirks.usb;
in {
  options.frost.hardware.quirks.usb = {
    disableAutosuspend = lib.mkEnableOption "Disable kernel USB autosuspend (`usbcore.autosuspend=-1`) for flaky hubs, docks, or HID peripherals";

    autosuspendDelay = lib.mkOption {
      type = lib.types.nullOr lib.types.int;
      default = null;
      example = 5;
      description = ''
        Optional custom `usbcore.autosuspend=<seconds>` delay.
        Ignored when `disableAutosuspend = true` (which sets `-1`).
      '';
    };
  };

  config = lib.mkMerge [
    (lib.mkIf cfg.disableAutosuspend {
      boot.kernelParams = ["usbcore.autosuspend=-1"];
    })

    (lib.mkIf (!cfg.disableAutosuspend && cfg.autosuspendDelay != null) {
      boot.kernelParams = ["usbcore.autosuspend=${toString cfg.autosuspendDelay}"];
    })
  ];
}
