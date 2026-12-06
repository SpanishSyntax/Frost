{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.frost.hardware.peripherals.i2c;
in {
  options.frost.hardware.peripherals.i2c = {
    enable = lib.mkEnableOption "I2C bus support and DDC/CI monitor control";

    ddcutil = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Whether to install `ddcutil` in system packages for DDC/CI external monitor control.";
    };
  };

  config = lib.mkIf cfg.enable {
    hardware.i2c.enable = true;

    environment.systemPackages = lib.optional cfg.ddcutil pkgs.ddcutil;
  };
}
