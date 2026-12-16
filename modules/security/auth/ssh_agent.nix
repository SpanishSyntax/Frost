{
  config,
  lib,
  ...
}: let
  cfg = config.frost.security.auth.ssh_agent;
in {
  options.frost.security.auth.ssh_agent = {
    enable = lib.mkEnableOption "SSH authentication agent management";

    agent = lib.mkOption {
      type = lib.types.enum [
        "openssh"
        "gcr"
        "onepassword"
        "none"
      ];
      default = "openssh";
      description = ''
        SSH authentication agent to run for user sessions:
        - `"openssh"`: Native OpenSSH `ssh-agent` (`programs.ssh.startAgent = true`). Full FIDO2/`-sk` (YubiKey) and standard key support; disables `gcr-ssh-agent`.
        - `"gcr"`: GNOME `gcr-ssh-agent` (`services.gnome.gcr-ssh-agent.enable = true`). Integrates with GNOME Keyring for passphrase auto-unlock.
        - `"onepassword"`: 1Password GUI SSH agent (`~/.1password/agent.sock`). Disables both `ssh-agent` and `gcr-ssh-agent`; requires `frost.security.secrets.onepassword.enable`.
        - `"none"`: Explicitly disable system SSH agents (`startAgent` and `gcr-ssh-agent`).
      '';
    };

    enableAskPassword = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Enable `programs.ssh.enableAskPassword` when `agent = \"openssh\"` for graphical passphrase/PIN prompts.";
    };

    addKeysToAgent = lib.mkOption {
      type = lib.types.str;
      default = "yes";
      example = "confirm";
      description = ''
        Value for `AddKeysToAgent` in `/etc/ssh/ssh_config` when `agent = "openssh"`.
        Accepts `"yes"`, `"no"`, `"ask"`, `"confirm"`, or a timeout interval (e.g. `"4h"`).
        Defaults to `"yes"` so keys are cached in `ssh-agent` automatically on first use.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = cfg.agent != "onepassword" || config.frost.security.secrets.onepassword.enable;
        message = "frost.security.auth.ssh_agent.agent = \"onepassword\" requires frost.security.secrets.onepassword.enable = true.";
      }
    ];

    programs.ssh = {
      startAgent = lib.mkForce (cfg.agent == "openssh");
      enableAskPassword = lib.mkIf (cfg.agent == "openssh") (lib.mkDefault cfg.enableAskPassword);
      extraConfig =
        lib.optionalString (cfg.agent == "openssh" && cfg.addKeysToAgent != "no") ''
          Host *
            AddKeysToAgent ${cfg.addKeysToAgent}
        ''
        + lib.optionalString (cfg.agent == "onepassword") ''
          Host *
            IdentityAgent ~/.1password/agent.sock
        '';
    };

    # Expose 1Password's SSH agent socket to both login shells and systemd/graphical
    # user sessions (UWSM, Hyprland, GNOME, Git SSH signing via `ssh-add -L`).
    environment.extraInit = lib.mkIf (cfg.agent == "onepassword") ''
      export SSH_AUTH_SOCK="$HOME/.1password/agent.sock"
    '';

    environment.etc."environment.d/60-frost-ssh-agent.conf" = lib.mkIf (cfg.agent == "onepassword") {
      text = ''
        SSH_AUTH_SOCK=$HOME/.1password/agent.sock
      '';
    };

    services.gnome.gcr-ssh-agent.enable = lib.mkForce (cfg.agent == "gcr");
  };
}
