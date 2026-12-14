{
  config,
  lib,
  ...
}: let
  cfg = config.frost.home.apps.ai.agents.opencode;
in {
  options.frost.home.apps.ai.agents.opencode = {
    enable = lib.mkEnableOption "Opencode";

    enableMcpIntegration = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Whether to integrate `programs.mcp.servers` into OpenCode.";
    };

    mutableSettings = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Keep OpenCode's main config files writable using Home Manager layered env config.";
    };

    settings = lib.mkOption {
      type = lib.types.attrs;
      default = {};
      description = "Additional OpenCode settings passed to `programs.opencode.settings`.";
    };

    context = lib.mkOption {
      type = lib.types.nullOr (lib.types.either lib.types.lines lib.types.path);
      default = null;
      description = "Global context written to `$XDG_CONFIG_HOME/opencode/AGENTS.md`.";
    };

    skills = lib.mkOption {
      type = lib.types.either (lib.types.attrsOf (lib.types.either lib.types.lines lib.types.path)) lib.types.path;
      default = {};
      description = "Skills directory or attrset passed to `programs.opencode.skills`.";
    };
  };

  config = lib.mkIf cfg.enable {
    programs.opencode =
      {
        enable = true;
        inherit (cfg) enableMcpIntegration mutableSettings settings skills;
      }
      // lib.optionalAttrs (cfg.context != null) {
        inherit (cfg) context;
      };
  };
}
