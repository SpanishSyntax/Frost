{
  pkgs,
  config,
  lib,
  inputs,
  ...
}: let
  cfg = config.frost.home.apps.ai.agents.antigravity;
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
  antigravityMcpFile = jsonFormat.generate "antigravity-mcp-config.json" {
    mcpServers = transformedServers;
  };
in {
  options.frost.home.apps.ai.agents.antigravity = {
    enable = lib.mkEnableOption "Google Antigravity";

    manageConfig = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Whether Home Manager should link Antigravity `~/.gemini` configs from `configsPath` (or Frost starter configs).";
    };

    manageLooseSkills = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Whether Home Manager should symlink `~/.gemini/config/skills` from `antigravity/skills`. Set false when all skills are bundled into plugins.";
    };

    manageLooseAgents = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Whether Home Manager should symlink `~/.gemini/config/agents` from `antigravity/agents`. Set false when all agents are bundled into plugins.";
    };

    plugins = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [];
      example = ["icebergs-studio" "academic-workbench"];
      description = "Local plugin directory names under `antigravity/plugins/` to symlink individually into `~/.gemini/config/plugins/` (preserves Marketplace plugins).";
    };

    enableMcpIntegration = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Whether to generate `~/.gemini/config/mcp_config.json` from `programs.mcp.servers` when enabled.";
    };
  };

  config = lib.mkIf cfg.enable (let
    mkSource = sub: config.frost.home.environment.mkSource "antigravity/${sub}";
  in {
    home.packages = [
      inputs.antigravity-nix.packages.${pkgs.stdenv.hostPlatform.system}.google-antigravity-cli
      inputs.antigravity-nix.packages.${pkgs.stdenv.hostPlatform.system}.google-antigravity
    ];

    home.file = lib.mkMerge ([
      (lib.mkIf useSharedMcp {
        ".gemini/config/mcp_config.json".source = antigravityMcpFile;
      })
      (lib.mkIf (cfg.manageConfig && !useSharedMcp) {
        ".gemini/config/mcp_config.json".source = mkSource "mcp_config.json";
      })
      (lib.mkIf cfg.manageConfig {
        ".gemini/config/GEMINI.md".source = mkSource "GEMINI.md";
      })
      (lib.mkIf (cfg.manageConfig && cfg.manageLooseSkills) {
        ".gemini/config/skills".source = mkSource "skills";
      })
      (lib.mkIf (cfg.manageConfig && cfg.manageLooseAgents) {
        ".gemini/config/agents".source = mkSource "agents";
      })
    ]
    ++ lib.optionals cfg.manageConfig (map (plugin: {
      ".gemini/config/plugins/${plugin}".source = mkSource "plugins/${plugin}";
    }) cfg.plugins));
  });
}
