{
  config,
  lib,
  inputs,
  ...
}: let
  cfg = config.frost.system.storage.impermanence;
in {
  imports = [inputs.impermanence.nixosModules.impermanence];

  options.frost.system.storage.impermanence = {
    enable = lib.mkEnableOption "Impermanence layer";
    persistPath = lib.mkOption {
      type = lib.types.str;
      default = "/persist";
      description = "Root mount path for persistent storage.";
    };
    persistMachineId = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Whether to persist /etc/machine-id in persistPath. Disable when managed declaratively (e.g. MicroVM SMBIOS machineId).";
    };
    directories = lib.mkOption {
      type = lib.types.listOf lib.types.anything;
      default = [];
      description = "Directories to persist across boots.";
    };
    files = lib.mkOption {
      type = lib.types.listOf lib.types.anything;
      default = [];
      description = "Files to persist across boots.";
    };
  };

  config = lib.mkIf cfg.enable {
    fileSystems."${cfg.persistPath}".neededForBoot = true;

    environment.persistence."${cfg.persistPath}" = {
      hideMounts = true;
      directories =
        [
          "/var/log"
          "/var/lib/nixos"
          "/var/lib/systemd/coredump"
        ]
        ++ cfg.directories;

      files =
        lib.optional cfg.persistMachineId "/etc/machine-id"
        ++ [
          "/var/lib/systemd/credential.secret"
        ]
        ++ cfg.files;
    };
  };
}
