{
  pkgs,
  config,
  lib,
  ...
}: let
  cfg = config.frost.home.apps.ai.agents.amp;
  jsonFormat = pkgs.formats.json {};
  isMcpEnabled = server: (server.enabled or null) != false && (server.disabled or false) != true;
  useSharedMcp =
    cfg.enableMcpIntegration
    && config.programs.mcp.enable
    && config.programs.mcp.servers != {};
  enabledServers = lib.filterAttrs (_: isMcpEnabled) config.programs.mcp.servers;
  transformedServers = lib.mapAttrs (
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
  ampSettings =
    cfg.settings
    // lib.optionalAttrs (useSharedMcp && transformedServers != {}) {
      "amp.mcpServers" = transformedServers;
    };
in {
  options.frost.home.apps.ai.agents.amp = {
    enable = lib.mkEnableOption "Sourcegraph Amp CLI";

    package = lib.mkOption {
      type = lib.types.package;
      default = pkgs.amp-cli;
      description = "The Sourcegraph Amp CLI package to install.";
    };

    enableMcpIntegration = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Whether to integrate `programs.mcp.servers` into `$XDG_CONFIG_HOME/amp/settings.json`.";
    };

    settings = lib.mkOption {
      type = lib.types.attrs;
      default = {};
      description = "Additional settings written to `$XDG_CONFIG_HOME/amp/settings.json`.";
    };
  };

  config = lib.mkIf cfg.enable {
    home.packages = [cfg.package];

    xdg.configFile."amp/settings.json" = lib.mkIf (ampSettings != {}) {
      source = jsonFormat.generate "amp-settings.json" ampSettings;
    };
  };
}
