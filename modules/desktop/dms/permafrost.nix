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
  kanshiConfig = pkgs.writeText "permafrost-kanshi.conf" ''
    profile undocked {
      output "${cfg.primaryOutput}" enable position 0,0
    }

    profile docked-single {
      output "${cfg.primaryOutput}" enable position 0,0
      output * disable
    }

    profile docked-multi {
      output "${cfg.primaryOutput}" enable position 0,0
      ...output * disable
    }
  '';
  airlockSession = pkgs.writeShellApplication {
    name = "permafrost-session";
    runtimeInputs = [pkgs.kanshi];
    text = ''
      kanshi -c ${lib.escapeShellArg kanshiConfig} &
      kanshi_pid=$!
      cleanup() {
        kill "$kanshi_pid" 2>/dev/null || true
        wait "$kanshi_pid" 2>/dev/null || true
      }
      trap cleanup EXIT INT TERM

      ${airlockCmd}
    '';
  };
  sessionCmd =
    if cfg.primaryOutput != null
    then lib.getExe airlockSession
    else airlockCmd;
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
    primaryOutput = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      example = "eDP-1";
      description = ''
        Pin the greeter to a single named output (e.g. `"eDP-1"`). Launches
        `kanshi` alongside `astra-airlock` inside Cage so external displays are
        disabled at startup and stay disabled across hotplug/wake events.
      '';
    };
    cageMode = lib.mkOption {
      type = lib.types.enum ["last" "extend"];
      default =
        if cfg.primaryOutput != null
        then "extend"
        else "last";
      defaultText = lib.literalExpression ''if config.frost.desktop.dms.permafrost.primaryOutput != null then "extend" else "last"'';
      description = ''
        Cage multi-monitor mode (`-m`). `"last"` renders only on the
        last-connected output (preventing stretching across multiple screens);
        `"extend"` enables all connected outputs (used when `primaryOutput` or
        manual `extraArgs` manage outputs via `wlr-output-management`).
      '';
    };
    extraArgs = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [];
      example = ["--tty"];
      description = "Extra CLI arguments passed to `astra-airlock`.";
    };
  };

  config = lib.mkIf (cfg.enable && cfg.package != null) {
    services.greetd = {
      enable = true;
      settings.default_session = {
        command =
          if cfg.compositor == "cage"
          then "${pkgs.cage}/bin/cage -s -m ${cfg.cageMode} -- ${sessionCmd} >/dev/null 2>&1"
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
