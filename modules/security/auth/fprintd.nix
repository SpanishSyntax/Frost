{
  config,
  lib,
  ...
}: let
  cfg = config.frost.security.auth.fprintd;
in {
  options.frost.security.auth.fprintd = {
    enable = lib.mkEnableOption "Fingerprint authentication daemon (`fprintd`) with impermanence support";

    enableOnLogin = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = ''
        Whether to enable fingerprint auth on `login` and `greetd` PAM services.
        Disabled by default so display managers (e.g. Airlock/greetd) pass the login password
        to `pam_gnome_keyring.so` for automatic keyring unlock instead of short-circuiting on fingerprint.
      '';
    };

    services = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [
        "sudo"
        "polkit-1"
      ];
      example = ["sudo" "polkit-1" "hyprlock" "swaylock"];
      description = "Additional PAM services where `fprintAuth` should be enabled.";
    };
  };

  config = lib.mkIf cfg.enable {
    # Native upstream libfprint supports modern Goodix sensors (e.g. Framework 13 27c6:609c)
    # directly via `goodixmoc` — do NOT enable proprietary `tod` drivers unless specifically required.
    services.fprintd.enable = true;

    security.pam.services = lib.mkMerge [
      {
        login.fprintAuth = cfg.enableOnLogin;
      }
      (lib.mkIf (config.services.greetd.enable or false) {
        greetd.fprintAuth = cfg.enableOnLogin;
      })
      (lib.genAttrs cfg.services (_: {
        fprintAuth = true;
      }))
    ];

    frost.system.storage.impermanence.directories = [
      "/var/lib/fprint"
    ];
  };
}
