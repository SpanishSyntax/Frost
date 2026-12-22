{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.frost.security.auth.polkit;
  wms = config.frost.desktop.wms or {};
  hasStandaloneWm = lib.any (wm: wm.enable or false) (lib.attrValues wms);

  agentSpecs = {
    soteria = {
      execStart = lib.getExe pkgs.soteria;
    };
    kde = {
      execStart = "${pkgs.kdePackages.polkit-kde-agent-1}/libexec/polkit-kde-authentication-agent-1";
      # polkit-kde-agent-1 uses Kirigami/QtQuick Controls 2 without hardcoding a style.
      # Outside Plasma, QT_STYLE_OVERRIDE (e.g. "Adwaita-dark" from GTK/Qt setups) causes
      # QQmlApplicationEngine to look for a non-existent QML module and crash.
      # Defaulting to org.kde.desktop bridges Kirigami controls to the active QStyle/QPalette
      # (including qtengine) and bundles qqc2-desktop-style so `agent = "kde"` is self-contained.
      extraSetup = ''
        unset QT_STYLE_OVERRIDE
        export QT_QUICK_CONTROLS_STYLE="''${QT_QUICK_CONTROLS_STYLE:-org.kde.desktop}"
        export QML2_IMPORT_PATH="${pkgs.kdePackages.qqc2-desktop-style}/lib/qt-6/qml''${QML2_IMPORT_PATH:+:$QML2_IMPORT_PATH}"
        export QT_PLUGIN_PATH="${pkgs.kdePackages.qqc2-desktop-style}/lib/qt-6/plugins''${QT_PLUGIN_PATH:+:$QT_PLUGIN_PATH}"
      '';
    };
    gnome = {
      execStart = "${pkgs.polkit_gnome}/libexec/polkit-gnome-authentication-agent-1";
    };
    mate = {
      execStart = "${pkgs.mate-polkit}/libexec/polkit-mate-authentication-agent-1";
    };
    pantheon = {
      execStart = "${pkgs.pantheon.pantheon-agent-polkit}/libexec/policykit-1-pantheon/io.elementary.desktop.agent-polkit";
    };
    hyprpolkitagent = {
      execStart = "${pkgs.hyprpolkitagent}/libexec/hyprpolkitagent";
    };
  };

  resolvedExecStart =
    if cfg.agent == "custom"
    then cfg.customExecStart
    else if cfg.agent == "none"
    then null
    else agentSpecs.${cfg.agent}.execStart;

  resolvedExtraSetup =
    if cfg.agent == "custom" || cfg.agent == "none"
    then ""
    else agentSpecs.${cfg.agent}.extraSetup or "";

  # Ensure XDG_SESSION_ID is exported for agents like Soteria that read it directly
  # (UWSM exposes it via %t/uwsm/env_session.conf; non-UWSM WMs fall back to loginctl).
  launchScript = pkgs.writeShellScript "frost-polkit-agent-launch" ''
    if [ -z "''${XDG_SESSION_ID:-}" ]; then
      XDG_SESSION_ID="$(${pkgs.systemd}/bin/loginctl list-sessions --no-legend \
        | ${pkgs.gawk}/bin/awk -v u="$USER" '$3 == u && $4 != "-" { print $1; exit }')"
      if [ -n "$XDG_SESSION_ID" ]; then
        export XDG_SESSION_ID
      fi
    fi
    ${resolvedExtraSetup}
    exec ${resolvedExecStart}
  '';

  # Skip starting the standalone Polkit UI agent inside full DEs that ship their own
  # built-in agent (handling colon-separated XDG_CURRENT_DESKTOP lists like `ubuntu:GNOME`).
  # Exiting non-zero from ExecCondition causes systemd to cleanly skip the unit (not fail).
  conditionScript = pkgs.writeShellScript "frost-polkit-agent-condition" ''
    desktops=":''${XDG_CURRENT_DESKTOP:-}:"
    ${lib.concatMapStringsSep "\n" (de: ''
        case "$desktops" in
          *:${de}:*) exit 1 ;;
        esac
      '')
      cfg.skipDesktops}
    exit 0
  '';
in {
  options.frost.security.auth.polkit = {
    enable = lib.mkEnableOption "Polkit daemon and policy framework";

    agent = lib.mkOption {
      type = lib.types.enum [
        "kde"
        "pantheon"
        "soteria"
        "gnome"
        "mate"
        "hyprpolkitagent"
        "custom"
        "none"
      ];
      default =
        if hasStandaloneWm
        then "kde"
        else "none";
      defaultText = lib.literalExpression ''if any frost.desktop.wms.*.enable then "kde" else "none"'';
      description = ''
        Graphical Polkit authentication agent UI started as `frost-polkit-agent.service`
        for standalone window managers / Wayland compositors:
        - `"kde"`: Qt6/Kirigami agent (`polkit-kde-agent-1`, full `pam_u2f`/biometric + `PAM_TEXT_INFO` cue support, inherits `qtengine` themes)
        - `"pantheon"`: Elementary GTK4/libadwaita Polkit agent (immediate `pam_u2f` touch, no inline cue text)
        - `"soteria"`: Lightweight Rust/GTK4 agent (password-first; does not initiate PAM until submit or display `PAM_TEXT_INFO` cues)
        - `"gnome"`: Classic GTK3 `polkit-gnome` agent
        - `"mate"`: Lightweight GTK3 `mate-polkit` agent
        - `"hyprpolkitagent"`: Hyprland `hyprtoolkit` agent
        - `"custom"`: Custom executable via `customExecStart` (e.g., Quickshell/Caelestia)
        - `"none"`: Daemon/policy only — no graphical agent unit (headless servers or shell-provided agents)
      '';
    };

    customExecStart = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      example = "/run/current-system/sw/bin/my-polkit-agent";
      description = "Command executed by `frost-polkit-agent.service` when `agent = \"custom\"`.";
    };

    skipDesktops = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [
        "GNOME"
        "KDE"
        "COSMIC"
        "Cinnamon"
        "X-Cinnamon"
        "MATE"
        "LXQt"
        "Budgie"
      ];
      description = ''
        `XDG_CURRENT_DESKTOP` entries (matched per colon-separated token) where
        `frost-polkit-agent.service` is skipped because the desktop environment already
        provides its own built-in Polkit agent.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = cfg.agent != "custom" || cfg.customExecStart != null;
        message = "frost.security.auth.polkit.customExecStart must be set when frost.security.auth.polkit.agent = \"custom\".";
      }
    ];

    security.polkit.enable = true;

    # Prevent packages that pull in `polkit_gnome` (e.g. desktop rices/tapes) from
    # racing `frost-polkit-agent.service` via XDG autostart (`/etc/xdg` precedes user profiles).
    environment.etc."xdg/autostart/polkit-gnome-authentication-agent-1.desktop" =
      lib.mkIf (cfg.agent != "none") {
        text = ''
          [Desktop Entry]
          Type=Application
          Name=PolicyKit Authentication Agent
          Hidden=true
        '';
      };

    systemd.user.services.frost-polkit-agent = lib.mkIf (cfg.agent != "none") {
      description = "Frost Polkit Authentication Agent (${cfg.agent})";
      partOf = ["graphical-session.target"];
      after = ["graphical-session.target"];
      wantedBy = ["graphical-session.target"];
      serviceConfig =
        {
          Type = "simple";
          EnvironmentFile = "-%t/uwsm/env_session.conf";
          ExecStart = "${launchScript}";
          Restart = "on-failure";
          RestartSec = 1;
          TimeoutStopSec = 10;
        }
        // lib.optionalAttrs (cfg.skipDesktops != []) {
          ExecCondition = "${conditionScript}";
        };
    };
  };
}
