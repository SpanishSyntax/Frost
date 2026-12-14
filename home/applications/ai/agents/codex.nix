{
  config,
  lib,
  ...
}: let
  cfg = config.frost.home.apps.ai.agents.codex;
in {
  options.frost.home.apps.ai.agents.codex = {
    enable = lib.mkEnableOption "OpenAI Codex CLI";

    enableMcpIntegration = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Whether to integrate `programs.mcp.servers` into Codex.";
    };

    mutableSettings = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Merge declared settings into writable Codex config during activation.";
    };

    settings = lib.mkOption {
      type = lib.types.attrs;
      default = {};
      description = "Additional Codex settings passed to `programs.codex.settings`.";
    };

    context = lib.mkOption {
      type = lib.types.nullOr (lib.types.either lib.types.lines lib.types.path);
      default = null;
      description = "Global context written to `CODEX_HOME/AGENTS.md`.";
    };

    skills = lib.mkOption {
      type = lib.types.either (lib.types.attrsOf (lib.types.either lib.types.lines lib.types.path)) lib.types.path;
      default = {};
      description = "Skills directory or attrset passed to `programs.codex.skills`.";
    };
  };

  config = lib.mkIf cfg.enable {
    programs.codex =
      {
        enable = true;
        inherit (cfg) enableMcpIntegration mutableSettings settings skills;
      }
      // lib.optionalAttrs (cfg.context != null) {
        inherit (cfg) context;
      };
  };
}
