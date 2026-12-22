{
  config,
  lib,
  pkgs,
  inputs,
  ...
}: let
  cfg = config.frost.home.desktop.tools.stowaway;
  defaultPkg =
    if inputs ? stowaway
    then inputs.stowaway.packages.${pkgs.stdenv.hostPlatform.system}.default
    else pkgs.writeShellScriptBin "stowaway" "echo 'stowaway input missing'; exit 1";
in {
  options.frost.home.desktop.tools.stowaway = {
    enable = lib.mkEnableOption "Stowaway Wayland clipboard & emoji menu";

    package = lib.mkOption {
      type = lib.types.package;
      default = defaultPkg;
      description = "The Stowaway package to use.";
    };

    systemd = {
      enable = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Whether to run Stowaway as a background systemd user service for instant overlay (<10ms).";
      };
    };
  };

  config = lib.mkIf cfg.enable {
    home.packages = [cfg.package];

    systemd.user.services.stowaway = lib.mkIf cfg.systemd.enable {
      Unit = {
        Description = "Stowaway Wayland Clipboard Daemon";
        PartOf = ["graphical-session.target"];
        After = ["graphical-session.target"];
        ConditionEnvironment = "!XDG_CURRENT_DESKTOP=GNOME";
      };
      Service = {
        ExecStart = "${cfg.package}/bin/stowaway --daemon --foreground";
        Restart = "on-failure";
        RestartSec = "1s";
      };
      Install = {
        WantedBy = ["graphical-session.target"];
      };
    };
  };
}
