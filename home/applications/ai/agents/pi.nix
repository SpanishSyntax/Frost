{
  config,
  lib,
  ...
}: let
  cfg = config.frost.home.apps.ai.agents.pi;
in {
  options.frost.home.apps.ai.agents.pi = {
    enable = lib.mkEnableOption "Pi Coding Agent";

    mutableSettings = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Merge declared settings into writable Pi settings during activation.";
    };

    settings = lib.mkOption {
      type = lib.types.attrs;
      default = {};
      description = "Additional Pi settings passed to `programs.pi-coding-agent.settings`.";
    };

    extraPackages = lib.mkOption {
      type = lib.types.listOf lib.types.package;
      default = [];
      description = "Extra packages added to Pi Coding Agent's PATH.";
    };

    context = lib.mkOption {
      type = lib.types.nullOr (lib.types.either lib.types.lines lib.types.path);
      default = null;
      description = "Global context written to `AGENTS.md` in Pi's configDir.";
    };
  };

  config = lib.mkIf cfg.enable {
    programs.pi-coding-agent =
      {
        enable = true;
        inherit (cfg) mutableSettings settings extraPackages;
      }
      // lib.optionalAttrs (cfg.context != null) {
        inherit (cfg) context;
      };
  };
}
