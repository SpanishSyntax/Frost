{
  pkgs,
  config,
  lib,
  host,
  ...
}: let
  cfg = config.frost.security.auth.pam;
in {
  options.frost.security.auth.pam = {
    enable = lib.mkEnableOption "PAM Yubi feature set";
    sopsFile = lib.mkOption {
      type = lib.types.nullOr lib.types.path;
      default = null;
      description = "SOPS file containing the PAM U2F authentication key.";
    };
    u2fKey = lib.mkOption {
      type = lib.types.str;
      default =
        if host != null
        then "u2f_keys_${host}"
        else "u2f_keys";
      description = "SOPS secret key name for PAM U2F authentication.";
    };
    interactive = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = ''
        Whether `pam_u2f` prompts and waits for Enter before testing for a U2F device.
        Leave `false` for YubiKeys with tactile touch sensors so Polkit/1Password and sudo
        accept a single tap and immediately fall back to password when unplugged.
      '';
    };
    enableOnLogin = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = ''
        Whether to enable `pam_u2f` globally across all PAM services including `login`/`greetd`.
        Disabled by default so display managers (e.g. PermaFrost/greetd) pass the login password
        to `pam_gnome_keyring.so` for automatic keyring unlock instead of short-circuiting on U2F.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    programs.yubikey-touch-detector.enable = true;

    systemd.user.services.yubikey-touch-detector = {
      serviceConfig.ExecStart = [
        "" # This clears the default package command configuration line
        "${pkgs.yubikey-touch-detector}/bin/yubikey-touch-detector --libnotify"
      ];
    };

    sops.secrets.u2f_keys = lib.mkIf (cfg.sopsFile != null) {
      mode = "0444";
      sopsFile = cfg.sopsFile;
      key = cfg.u2fKey;
    };

    security.pam.u2f = {
      enable = cfg.enableOnLogin;
      control = "sufficient";
      settings =
        {
          cue = true;
          interactive = cfg.interactive;
        }
        // lib.optionalAttrs (cfg.sopsFile != null) {
          authfile = config.sops.secrets.u2f_keys.path;
        };
    };

    security.pam.services = {
      sudo.u2f.enable = true;
      "1password".u2f.enable = true;
      polkit-1.u2f.enable = true;
    };
  };
}
