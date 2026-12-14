{
  pkgs,
  config,
  lib,
  inputs,
  ...
}: let
  cfg = config.frost.home.apps.ai.agents.hermes;
  system = pkgs.stdenv.hostPlatform.system;
  yamlFormat = pkgs.formats.yaml {};
  hermesHome = "${config.home.homeDirectory}/.hermes";
  hermesConfigPath = "${hermesHome}/config.yaml";

  isMcpEnabled = server: (server.enabled or null) != false && (server.disabled or false) != true;
  useSharedMcp =
    cfg.enableMcpIntegration
    && config.programs.mcp.enable
    && config.programs.mcp.servers != {};
  enabledServers = lib.filterAttrs (_: isMcpEnabled) config.programs.mcp.servers;
  hermesMcpServers = lib.mapAttrs (
    name: server:
      lib.hm.mcp.transformMcpServer {
        inherit server;
        exclude = ["enabled" "type"];
        extraTransforms = [
          (lib.hm.mcp.wrapEnvFilesCommand {inherit pkgs name;})
        ];
      }
  )
  enabledServers;

  hermesStaticConfig =
    cfg.settings
    // lib.optionalAttrs (useSharedMcp && hermesMcpServers != {}) {
      mcp_servers = hermesMcpServers;
    };

  hermesStaticFile = yamlFormat.generate "hermes-config.yaml" hermesStaticConfig;

  inferredAgentPython =
    if (cfg.package ? passthru) && (cfg.package.passthru ? hermesVenv)
    then "${cfg.package.passthru.hermesVenv}/bin/python3"
    else null;

  inferredAgentDir =
    if (cfg.package ? passthru) && (cfg.package.passthru ? hermesAgentDir)
    then "${cfg.package.passthru.hermesAgentDir}"
    else null;

  webuiUrl = "http://${cfg.webui.host}:${toString cfg.webui.port}";

  webuiEnv =
    lib.mapAttrsToList (k: v: "${k}=${v}") (
      {
        PATH = "${config.home.profileDirectory}/bin:/run/current-system/sw/bin";
        HERMES_HOME = hermesHome;
        HERMES_WEBUI_HOST = cfg.webui.host;
        HERMES_WEBUI_PORT = toString cfg.webui.port;
        HERMES_WEBUI_STATE_DIR = cfg.webui.stateDir;
      }
      // lib.optionalAttrs (inferredAgentDir != null) {
        HERMES_WEBUI_AGENT_DIR = inferredAgentDir;
      }
      // lib.optionalAttrs (inferredAgentPython != null) {
        HERMES_WEBUI_PYTHON = inferredAgentPython;
      }
      // cfg.webui.extraEnvironment
    );

  panelPython = pkgs.python3.withPackages (ps: [ps.pygobject3]);
  panelScript = pkgs.writeText "hermes-panel.py" ''
    import os
    import sys
    import gi

    gi.require_version("Gtk", "4.0")
    gi.require_version("WebKit", "6.0")
    from gi.repository import Gtk, Gio, WebKit

    URL = sys.argv[1] if len(sys.argv) > 1 else "${webuiUrl}"
    DATA_DIR = os.path.expanduser("~/.local/share/hermes-panel")
    os.makedirs(DATA_DIR, exist_ok=True)


    class HermesPanelApp(Gtk.Application):
        def __init__(self):
            super().__init__(
                application_id="dev.frost.hermes-panel",
                flags=Gio.ApplicationFlags.FLAGS_NONE,
            )

        def do_activate(self):
            win = self.props.active_window
            if win is not None:
                win.present()
                return

            win = Gtk.ApplicationWindow(application=self)
            win.set_title("Hermes")
            win.set_decorated(False)
            win.set_default_size(520, 960)

            network_session = WebKit.NetworkSession.new(
                os.path.join(DATA_DIR, "data"),
                os.path.join(DATA_DIR, "cache"),
            )
            webview = WebKit.WebView(network_session=network_session)
            settings = webview.get_settings()
            settings.set_enable_developer_extras(False)
            settings.set_javascript_can_access_clipboard(True)
            settings.set_enable_media_stream(True)

            webview.load_uri(URL)
            win.set_child(webview)
            win.present()


    if __name__ == "__main__":
        app = HermesPanelApp()
        sys.exit(app.run([]))
  '';

  hermesPanel = pkgs.stdenvNoCC.mkDerivation {
    name = "hermes-panel";
    dontUnpack = true;
    nativeBuildInputs = [pkgs.wrapGAppsHook4 pkgs.gobject-introspection];
    buildInputs = [pkgs.gtk4 pkgs.webkitgtk_6_0 pkgs.glib-networking];
    installPhase = ''
      mkdir -p "$out/bin"
      cat > "$out/bin/hermes-panel" <<'EOF'
      #!${pkgs.bash}/bin/bash
      exec ${panelPython}/bin/python3 ${panelScript} "$@"
      EOF
      chmod +x "$out/bin/hermes-panel"
    '';
  };

  hermesPanelToggle = pkgs.writeShellApplication {
    name = "hermes-panel-toggle";
    runtimeInputs = [pkgs.hyprland pkgs.jq hermesPanel];
    text = ''
      if hyprctl clients -j | jq -e '.[] | select(.class == "dev.frost.hermes-panel")' >/dev/null 2>&1; then
        hyprctl dispatch togglespecialworkspace ai
      else
        hyprctl dispatch exec "[workspace special:ai] hermes-panel ${webuiUrl}"
      fi
    '';
  };
in {
  options.frost.home.apps.ai.agents.hermes = {
    enable = lib.mkEnableOption "Nous Research Hermes Agent";

    package = lib.mkOption {
      type = lib.types.package;
      default = inputs.hermes-agent.packages.${system}.default;
      description = "The Hermes Agent package to install.";
    };

    desktop.enable = lib.mkEnableOption "Hermes Electron desktop app";

    webui = {
      enable = lib.mkEnableOption "Hermes WebUI (nesquena/hermes-webui) local service + GTK4/WebKitGTK panel";

      package = lib.mkOption {
        type = lib.types.package;
        default = inputs.hermes-webui.packages.${system}.default;
        description = "The hermes-webui package to use.";
      };

      host = lib.mkOption {
        type = lib.types.str;
        default = "127.0.0.1";
        description = "Bind address for Hermes WebUI.";
      };

      port = lib.mkOption {
        type = lib.types.port;
        default = 8787;
        description = "Port where Hermes WebUI listens.";
      };

      stateDir = lib.mkOption {
        type = lib.types.str;
        default = "${config.xdg.stateHome}/hermes-webui";
        description = "Persistent state directory for Hermes WebUI.";
      };

      extraEnvironment = lib.mkOption {
        type = lib.types.attrsOf lib.types.str;
        default = {};
        description = "Additional environment variables passed to the hermes-webui service.";
      };
    };

    enableMcpIntegration = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Whether to merge `programs.mcp.servers` into `~/.hermes/config.yaml`.";
    };

    settings = lib.mkOption {
      type = lib.types.attrs;
      default = {};
      description = "Additional settings merged into `~/.hermes/config.yaml`.";
    };
  };

  config = lib.mkIf cfg.enable {
    home.packages =
      [cfg.package]
      ++ lib.optional cfg.desktop.enable inputs.hermes-agent.packages.${system}.desktop
      ++ lib.optionals cfg.webui.enable [
        cfg.webui.package
        hermesPanel
        hermesPanelToggle
      ];

    home.activation.hermesConfig = lib.mkIf (hermesStaticConfig != {}) (
      lib.hm.dag.entryAfter ["linkGeneration"] (
        ''
          mkdir -p ${lib.escapeShellArg hermesHome}
        ''
        + lib.hm.generators.mkImpureConfigMerger {
          inherit pkgs;
          format = "yaml";
          empty = "{}";
          path = hermesConfigPath;
          staticSettings = hermesStaticFile;
          jqOperation = "$dynamic * $static";
        }
      )
    );

    systemd.user.services.hermes-webui = lib.mkIf cfg.webui.enable {
      Unit = {
        Description = "Hermes WebUI (Local AI Assistant Frontend)";
        After = ["network-online.target" "mcp-gateway.service"];
        Wants = ["network-online.target"];
      };
      Service = {
        Type = "simple";
        ExecStartPre = "${pkgs.coreutils}/bin/mkdir -p ${lib.escapeShellArg cfg.webui.stateDir}";
        ExecStart = "${cfg.webui.package}/bin/hermes-webui --foreground";
        Environment = webuiEnv;
        Restart = "on-failure";
        RestartSec = 3;
        TimeoutStopSec = 10;
      };
      Install = {
        WantedBy = ["default.target"];
      };
    };
  };
}
