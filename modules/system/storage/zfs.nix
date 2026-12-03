{
  config,
  lib,
  ...
}: let
  cfg = config.frost.system.storage.zfs;
in {
  options.frost.system.storage.zfs = {
    enable = lib.mkEnableOption "ZFS Support";
    extraPools = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [];
      description = "List of extra ZFS pools to import automatically on boot.";
    };
    autoScrub = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Whether to enable periodic ZFS pool scrubbing.";
    };
    autoTrim = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Whether to enable periodic ZFS pool trimming.";
    };
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = config.networking.hostId != null;
        message = "ZFS requires a 32-bit hostId to be set via frost.network.stack.networking.hostId (or networking.hostId).";
      }
    ];

    boot = {
      supportedFilesystems = ["zfs"];
      zfs = {
        forceImportRoot = false;
        inherit (cfg) extraPools;
      };
    };

    services.zfs = {
      autoScrub.enable = cfg.autoScrub;
      trim.enable = cfg.autoTrim;
    };
  };
}
