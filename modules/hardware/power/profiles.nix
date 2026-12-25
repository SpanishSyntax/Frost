{
  config,
  lib,
  ...
}: let
  cfg = config.frost.hardware.power.profiles;
in {
  options.frost.hardware.power.profiles = {
    enable = lib.mkEnableOption "System power profile management (PPD, TuneD, or TLP)";

    backend = lib.mkOption {
      type = lib.types.enum ["ppd" "tuned" "tlp"];
      default = "ppd";
      description = ''
        Power profile daemon backend:
        - `ppd`: `power-profiles-daemon` (recommended for Framework, Caelestia/Quickshell, GNOME, and KDE; talks to ACPI platform profiles & EPP).
        - `tuned`: Red Hat TuneD with `ppdSupport` enabled so D-Bus clients (Caelestia/GNOME) keep working.
        - `tlp`: Granular legacy laptop power tuner (disables `power-profiles-daemon` to avoid NixOS assertion conflicts).
      '';
    };

    tlpSettings = lib.mkOption {
      type = lib.types.attrsOf lib.types.anything;
      default = {};
      description = "Extra settings passed to `services.tlp.settings` when `backend = \"tlp\"`.";
    };

    thermald = {
      enable = lib.mkEnableOption "Intel thermald dynamic thermal management daemon";
    };
  };

  config = lib.mkMerge [
    (lib.mkIf cfg.enable {
      services.power-profiles-daemon.enable =
        if cfg.backend == "ppd"
        then true
        else lib.mkForce false;

      services.tuned = lib.mkIf (cfg.backend == "tuned") {
        enable = true;
        ppdSupport = true;
      };

      services.tlp = lib.mkIf (cfg.backend == "tlp") {
        enable = true;
        settings = cfg.tlpSettings;
      };
    })

    (lib.mkIf cfg.thermald.enable {
      services.thermald.enable = true;
    })
  ];
}
