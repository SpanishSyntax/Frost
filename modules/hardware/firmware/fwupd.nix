{
  config,
  lib,
  ...
}: let
  cfg = config.frost.hardware.firmware.fwupd;
in {
  options.frost.hardware.firmware.fwupd = {
    enable = lib.mkEnableOption "LVFS firmware update daemon (`fwupd`) with impermanence support";

    extraRemotes = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [];
      example = ["lvfs-testing"];
      description = "Additional LVFS remotes to enable (e.g. `\"lvfs-testing\"` for pre-release BIOS/peripheral firmware).";
    };
  };

  config = lib.mkIf cfg.enable {
    services.fwupd = {
      enable = true;
      inherit (cfg) extraRemotes;
    };

    frost.system.storage.impermanence.directories = [
      "/var/lib/fwupd"
    ];
  };
}
