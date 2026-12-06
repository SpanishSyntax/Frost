{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.frost.hardware.sensors.wluma;
  tomlFormat = pkgs.formats.toml {};

  staticConfigDir = pkgs.runCommand "wluma-xdg-config" {} ''
    mkdir -p "$out/wluma"
    ln -s ${tomlFormat.generate "wluma-config.toml" cfg.settings} "$out/wluma/config.toml"
  '';

  wlumaWrapper = pkgs.writeShellApplication {
    name = "frost-wluma";
    runtimeInputs = [
      cfg.package
      pkgs.coreutils
    ];
    text = ''
      USER_CFG_HOME="''${XDG_CONFIG_HOME:-$HOME/.config}"
      if [ -f "$USER_CFG_HOME/wluma/config.toml" ]; then
        exec wluma
      fi

      ${
        if cfg.settings != {}
        then ''
          export XDG_CONFIG_HOME="${staticConfigDir}"
          exec wluma
        ''
        else ''
          RUNTIME_CFG_HOME="''${XDG_RUNTIME_DIR:-/tmp}/frost-wluma"
          mkdir -p "$RUNTIME_CFG_HOME/wluma"
          CFG_FILE="$RUNTIME_CFG_HOME/wluma/config.toml"

          BACKLIGHT_PATH="/sys/class/backlight/intel_backlight"
          OUTPUT_NAME="eDP-1"
          for bl in /sys/class/backlight/*; do
            if [ -e "$bl" ]; then
              REAL_BL="$(readlink -f "$bl" 2>/dev/null || printf '%s' "$bl")"
              parent_drm="$(basename "$(dirname "$REAL_BL")")"
              case "$parent_drm" in
                card*-*)
                  OUTPUT_NAME="''${parent_drm#card*-}"
                  ;;
              esac
              BACKLIGHT_PATH="$bl"
              break
            fi
          done

          cat >"$CFG_FILE" <<EOF
          [als.iio]
          path = "/sys/bus/iio/devices"
          thresholds = { 0 = "night", 20 = "dark", 80 = "dim", 250 = "normal", 500 = "bright", 800 = "outdoors" }

          [[output.backlight]]
          name = "$OUTPUT_NAME"
          path = "$BACKLIGHT_PATH"
          capturer = "${cfg.capturer}"
          EOF

          ${lib.optionalString cfg.keyboardBacklight ''
            for kbd in /sys/bus/platform/devices/*/leds/*::kbd_backlight; do
              if [ -d "$kbd" ]; then
                kbd_name="keyboard-$(basename "$kbd" | cut -d: -f1)"
                cat >>"$CFG_FILE" <<EOF

          [[keyboard]]
          name = "$kbd_name"
          path = "$kbd"
          EOF
                break
              fi
            done
          ''}

          export XDG_CONFIG_HOME="$RUNTIME_CFG_HOME"
          exec wluma
        ''
      }
    '';
  };
  wlumaToggle = pkgs.writeShellApplication {
    name = "wluma-toggle";
    runtimeInputs = [
      pkgs.libnotify
      pkgs.systemd
    ];
    text = ''
      ACTION="''${1:-toggle}"
      QUIET=0
      if [ "$ACTION" = "--quiet" ]; then
        QUIET=1
        ACTION="toggle"
      elif [ "''${2:-}" = "--quiet" ]; then
        QUIET=1
      fi

      notify_state() {
        local state="$1"
        local icon="$2"
        [ "$QUIET" -eq 1 ] && return 0
        notify-send \
          -a "Auto-Brightness" \
          -i "$icon" \
          -u low \
          -h string:x-canonical-private-synchronous:wluma-toggle \
          "Auto-Brightness" "$state" || true
      }

      is_active() {
        systemctl --user is-active --quiet wluma.service
      }

      start_wluma() {
        if systemctl --user start wluma.service && is_active; then
          notify_state "Enabled (ambient light sensor)" "display-brightness-symbolic"
        else
          notify_state "Failed to start wluma" "dialog-warning-symbolic"
          exit 1
        fi
      }

      stop_wluma() {
        systemctl --user stop wluma.service
        notify_state "Disabled (manual brightness)" "display-brightness-off-symbolic"
      }

      case "$ACTION" in
        toggle)
          if is_active; then
            stop_wluma
          else
            start_wluma
          fi
          ;;
        on|enable|start)
          start_wluma
          ;;
        off|disable|stop)
          stop_wluma
          ;;
        status)
          if is_active; then
            echo "enabled"
            exit 0
          else
            echo "disabled"
            exit 1
          fi
          ;;
        *)
          echo "Usage: wluma-toggle [toggle|on|off|status] [--quiet]" >&2
          exit 2
          ;;
      esac
    '';
  };
in {
  options.frost.hardware.sensors.wluma = {
    enable = lib.mkEnableOption "wluma Wayland automatic brightness daemon";

    autoStart = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = ''
        Whether to start `wluma.service` automatically with `graphical-session.target`.
        Set to `false` to leave auto-brightness disabled at login and toggle it on demand via `wluma-toggle`.
      '';
    };

    package = lib.mkOption {
      type = lib.types.package;
      default = pkgs.wluma;
      description = "The wluma package to use.";
    };

    capturer = lib.mkOption {
      type = lib.types.enum [
        "none"
        "wayland"
        "ext-image-copy-capture-v1"
        "wlr-screencopy-unstable-v1"
        "wlr-export-dmabuf-unstable-v1"
      ];
      default = "none";
      description = ''
        Screen content capturer backend for `wluma`.
        Defaults to `"none"` (pure IIO ambient light sensor adaptive brightness), which avoids
        continuous Wayland DMA-BUF screencopy GPU/RAM overhead and prevents Hyprland EGL
        renderbuffer segfaults during screen rotation or modesetting.
      '';
    };

    keyboardBacklight = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Whether wluma should also auto-discover and manage platform keyboard backlights (`*::kbd_backlight`).";
    };

    settings = lib.mkOption {
      type = tomlFormat.type;
      default = {};
      description = ''
        Optional explicit TOML configuration written to `/etc/xdg/wluma/config.toml`.
        When empty, Frost auto-generates a runtime `config.toml` targeting the detected
        `/sys/class/backlight/*` device with `capturer = config.frost.hardware.sensors.wluma.capturer`.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    frost.hardware.sensors.iio.enable = lib.mkDefault true;

    environment.systemPackages = [
      cfg.package
      wlumaToggle
    ];

    # Allow the active seat user and `video` group to write sysfs backlight brightness
    services.udev.extraRules = ''
      ACTION=="add", SUBSYSTEM=="backlight", RUN+="${pkgs.coreutils}/bin/chgrp video /sys/class/backlight/%k/brightness", RUN+="${pkgs.coreutils}/bin/chmod g+w /sys/class/backlight/%k/brightness", TAG+="uaccess"
      ACTION=="add", SUBSYSTEM=="leds", KERNEL=="*::kbd_backlight", RUN+="${pkgs.coreutils}/bin/chgrp video /sys/class/leds/%k/brightness", RUN+="${pkgs.coreutils}/bin/chmod g+w /sys/class/leds/%k/brightness", TAG+="uaccess"
    '';

    environment.etc."xdg/wluma/config.toml" = lib.mkIf (cfg.settings != {}) {
      source = tomlFormat.generate "wluma-config.toml" cfg.settings;
    };

    systemd.user.services.wluma = {
      description = "wluma automatic Wayland display brightness daemon";
      partOf = ["graphical-session.target"];
      after = ["graphical-session.target"];
      wantedBy = lib.optionals cfg.autoStart ["graphical-session.target"];
      unitConfig.ConditionEnvironment = [
        "WAYLAND_DISPLAY"
        "!XDG_CURRENT_DESKTOP=GNOME"
      ];
      serviceConfig = {
        Type = "simple";
        ExecStart = "${wlumaWrapper}/bin/frost-wluma";
        Restart = "on-failure";
        RestartSec = 2;
      };
    };
  };
}
