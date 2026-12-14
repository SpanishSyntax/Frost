{
  config,
  lib,
  ...
}: let
  cfg = config.frost.home.apps.ai.agents.claude_code;
in {
  options.frost.home.apps.ai.agents.claude_code = {
    enable = lib.mkEnableOption "Claude Code";

    enableMcpIntegration = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Whether to integrate `programs.mcp.servers` into Claude Code.";
    };

    mutableSettings = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Merge declared settings into writable Claude Code settings during activation.";
    };

    settings = lib.mkOption {
      type = lib.types.attrs;
      default = {};
      description = "Additional Claude Code settings passed to `programs.claude-code.settings`.";
    };

    context = lib.mkOption {
      type = lib.types.nullOr (lib.types.either lib.types.lines lib.types.path);
      default = null;
      description = "Global context written to Claude Code's `CLAUDE.md`.";
    };

    skills = lib.mkOption {
      type = lib.types.either (lib.types.attrsOf (lib.types.either lib.types.lines lib.types.path)) lib.types.path;
      default = {};
      description = "Skills directory or attrset passed to `programs.claude-code.skills`.";
    };
  };

  config = lib.mkIf cfg.enable {
    programs.claude-code =
      {
        enable = true;
        inherit (cfg) enableMcpIntegration mutableSettings settings skills;
      }
      // lib.optionalAttrs (cfg.context != null) {
        inherit (cfg) context;
      };
  };
}
