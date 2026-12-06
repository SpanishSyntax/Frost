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
  hyprlandPkg =
    if (config.programs.hyprland.package or null) != null
    then config.programs.hyprland.package
    else pkgs.hyprland;
  kbLayout = config.services.xserver.xkb.layout or "us";
  kbVariant = config.services.xserver.xkb.variant or "";
  hyprlandConfig = pkgs.writeText "permafrost-hyprland.lua" ''
    ${
      if cfg.primaryOutput != null
      then ''
        hl.monitor({ output = ${builtins.toJSON cfg.primaryOutput}, mode = "preferred", position = "0x0", scale = 1 })
        hl.monitor({ output = "", disabled = true })
      ''
      else ''
        hl.monitor({ output = "", mode = "preferred", position = "auto", scale = 1 })
      ''
    }

    hl.config({
      animations = { enabled = false },
      ${lib.optionalString cfg.debug "debug = { enable_stdout_logs = true },"}
      decoration = {
        blur = { enabled = false },
        shadow = { enabled = false },
      },
      ecosystem = {
        no_update_news = true,
        no_donation_nag = true,
      },
      general = {
        gaps_in = 0,
        gaps_out = 0,
        border_size = 0,
      },
      input = {
        kb_layout = ${builtins.toJSON kbLayout},
        kb_variant = ${builtins.toJSON kbVariant},
        numlock_by_default = false,
        repeat_delay = 250,
        repeat_rate = 35,
        touchpad = {
          natural_scroll = true,
          disable_while_typing = true,
          scroll_factor = 0.3,
        },
      },
      misc = {
        disable_autoreload = true,
        disable_hyprland_logo = true,
        force_default_wallpaper = 0,
        background_color = 0x000000,
      },
    })

    hl.env("XCURSOR_THEME", ${builtins.toJSON cfg.cursorTheme})
    hl.env("XCURSOR_SIZE", ${builtins.toJSON (toString cfg.cursorSize)})
    hl.env("HYPRCURSOR_THEME", ${builtins.toJSON cfg.cursorTheme})
    hl.env("HYPRCURSOR_SIZE", ${builtins.toJSON (toString cfg.cursorSize)})

    hl.on("hyprland.start", function()
      hl.exec_cmd(${builtins.toJSON "${hyprlandPkg}/bin/hyprctl setcursor ${cfg.cursorTheme} ${toString cfg.cursorSize}"})
      hl.exec_cmd(${builtins.toJSON "${airlockCmd}; ${hyprlandPkg}/bin/hyprctl dispatch exit"})
    end)
  '';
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
      ${lib.optionalString cfg.debug ''
        echo "=== permafrost-session start $(date -Is) ===" >&2
        echo "USER=''${USER:-} HOME=''${HOME:-} XDG_RUNTIME_DIR=''${XDG_RUNTIME_DIR:-} WAYLAND_DISPLAY=''${WAYLAND_DISPLAY:-}" >&2
      ''}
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
  cageFlags = lib.concatStringsSep " " (
    ["-s"]
    ++ lib.optional cfg.debug "-D"
    ++ ["-m" cfg.cageMode]
  );
  logRedirect =
    if cfg.debug
    then ">/var/cache/astra-airlock/greeter.log 2>&1"
    else ">/dev/null 2>&1";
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
        Pin the greeter to a single named output (e.g. `"eDP-1"`). Under
        Hyprland, disables all other outputs via `hl.monitor` (immune to
        hotplug/HPD bounces). Under Cage, launches `kanshi` alongside
        `astra-airlock`.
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
    cursorTheme = lib.mkOption {
      type = lib.types.str;
      default = "Bibata-Modern-Classic";
      description = "Cursor theme used in the PermaFrost greeter.";
    };
    cursorSize = lib.mkOption {
      type = lib.types.int;
      default = 24;
      description = "Cursor size used in the PermaFrost greeter.";
    };
    cursorPackage = lib.mkOption {
      type = lib.types.nullOr lib.types.package;
      default = pkgs.bibata-cursors;
      description = "Cursor theme package installed system-wide so the `greeter` user can load `cursorTheme`.";
    };
    debug = lib.mkEnableOption "debug logging to /var/cache/astra-airlock/greeter.log";
  };

  config = lib.mkIf (cfg.enable && cfg.package != null) {
    services.greetd = {
      enable = true;
      settings.default_session = {
        command =
          if cfg.compositor == "cage"
          then "${pkgs.cage}/bin/cage ${cageFlags} -- ${sessionCmd} ${logRedirect}"
          else "${hyprlandPkg}/bin/start-hyprland -- -c ${hyprlandConfig} ${logRedirect}";
        user = "greeter";
      };
    };

    environment.systemPackages = lib.optional (cfg.cursorPackage != null) cfg.cursorPackage;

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
