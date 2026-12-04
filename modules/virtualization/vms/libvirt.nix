{
  pkgs,
  config,
  lib,
  ...
}: let
  cfg = config.frost.virtualization.vms.libvirt;
in {
  options.frost.virtualization.vms.libvirt = {
    enable = lib.mkEnableOption "Libvirt feature set";

    usbRedirection.enable = lib.mkEnableOption "SPICE USB redirection for guests";

    virtiofs = {
      enable = lib.mkEnableOption "VirtioFS shared folders via virtiofsd";

      sharedDir = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = "/var/lib/libvirt/share";
        description = "Host directory managed via tmpfiles for VirtioFS guest sharing (null to disable directory creation).";
      };
    };

    runAsRoot = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Run libvirt QEMU processes as root instead of an unprivileged user.";
    };

    dbus.enable = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Enable D-Bus support for libvirtd.";
    };

    nss = {
      enable = lib.mkEnableOption "Libvirt NSS hostname resolution on the host";

      enableGuest = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Resolve guest-reported hostnames in addition to libvirt DHCP leases.";
      };
    };
  };

  config = lib.mkIf cfg.enable {
    virtualisation.libvirtd = {
      enable = true;
      dbus.enable = cfg.dbus.enable;
      nss = {
        enable = cfg.nss.enable;
        enableGuest = cfg.nss.enableGuest;
      };
      qemu = {
        package = pkgs.qemu_kvm;
        runAsRoot = cfg.runAsRoot;
        swtpm.enable = true;
        vhostUserPackages = lib.optionals cfg.virtiofs.enable [pkgs.virtiofsd];
      };
    };

    virtualisation.spiceUSBRedirection.enable = cfg.usbRedirection.enable;

    systemd.tmpfiles.rules = lib.optionals (cfg.virtiofs.enable && cfg.virtiofs.sharedDir != null) [
      "d ${cfg.virtiofs.sharedDir} 2775 root libvirtd -"
      "a+ ${cfg.virtiofs.sharedDir} - - - - d:g:libvirtd:rwx,g:libvirtd:rwx"
    ];

    environment.sessionVariables.LIBVIRT_DEFAULT_URI = "qemu:///system";

    networking.firewall.trustedInterfaces = ["virbr0"];

    frost.system.storage.impermanence.directories = [
      "/var/lib/libvirt"
    ];
  };
}
