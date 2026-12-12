{
  pkgs,
  config,
  lib,
  inputs,
  ...
}: let
  cfg = config.frost.home.apps.ai.hermes;
  system = pkgs.stdenv.hostPlatform.system;
  yamlFormat = pkgs.formats.yaml {};
  hermesConfigPath = "${config.home.homeDirectory}/.hermes/config.yaml";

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
in {
  options.frost.home.apps.ai.hermes = {
    enable = lib.mkEnableOption "Nous Research Hermes Agent";

    package = lib.mkOption {
      type = lib.types.package;
      default = inputs.hermes-agent.packages.${system}.default;
      description = "The Hermes Agent package to install.";
    };

    desktop.enable = lib.mkEnableOption "Hermes Electron desktop app";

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
      ++ lib.optional cfg.desktop.enable inputs.hermes-agent.packages.${system}.desktop;

    home.activation.hermesConfig = lib.mkIf (hermesStaticConfig != {}) (
      lib.hm.dag.entryAfter ["linkGeneration"] (
        ''
          mkdir -p ${lib.escapeShellArg "${config.home.homeDirectory}/.hermes"}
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
  };
}
