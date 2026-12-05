{
  config,
  lib,
  pkgs,
  inputs,
  ...
}: let
  cfg = config.frost.desktop.dms.permafrost;
  pkg =
    if inputs ? permafrost
    then inputs.permafrost.packages.${pkgs.stdenv.hostPlatform.system}.default
    else null;
  airlockCmd = lib.concatStringsSep " " (
    ["${cfg.package}/bin/astra-airlock"]
    ++ map lib.escapeShellArg cfg.extraArgs
  );
in {
  options.frost.desktop.dms.permafrost = {
    enable = lib.mkEnableOption "PermaFrost Material 3 display manager greeter";
    package = lib.mkOption {
      type = lib.types.nullOr lib.types.package;
      default = pkg;
      description = "The PermaFrost greeter package to use.";
    };
    compositor = lib.mkOption {
      type = lib.types.enum ["cage" "hyprland"];
      default = "cage";
      description = "The Wayland compositor to run the greeter in.";
    };
    cageMode = lib.mkOption {
      type = lib.types.enum ["last" "extend"];
      default = "last";
      description = ''
        Cage multi-monitor mode (`-m`). `"last"` renders only on the
        last-connected output (preventing stretching across multiple screens);
        `"extend"` enables all connected outputs (required when selecting a
        specific output via `extraArgs` like `["--only" "eDP-1"]`).
      '';
    };
    extraArgs = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [];
      example = ["--only" "HDMI-A-1"];
      description = "Extra CLI arguments passed to `astra-airlock` (e.g. `wlr-randr` monitor flags).";
    };
  };

  config = lib.mkIf (cfg.enable && cfg.package != null) {
    services.greetd = {
      enable = true;
      settings.default_session = {
        command =
          if cfg.compositor == "cage"
          then "${pkgs.cage}/bin/cage -s -m ${cfg.cageMode} -- ${airlockCmd} >/dev/null 2>&1"
          else "${pkgs.hyprland}/bin/Hyprland >/dev/null 2>&1";
        user = "greeter";
      };
    };

    frost.desktop.dms.defaultSession =
      lib.mkIf (config.frost.desktop.wms.hyprland.enable or false) (lib.mkDefault "hyprland-uwsm");

    systemd.tmpfiles.rules = [
      "d /var/cache/astra-airlock 0755 greeter greeter -"
    ];

    frost.system.storage.impermanence.directories = [
      {
        directory = "/var/cache/astra-airlock";
        user = "greeter";
        group = "greeter";
        mode = "0755";
      }
    ];
  };
}
