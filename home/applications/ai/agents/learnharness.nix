{
  pkgs,
  config,
  lib,
  inputs,
  ...
}: let
  cfg = config.frost.home.apps.ai.agents.learnharness;
  env =
    lib.optionalAttrs (cfg.dataPath != null) {LH_DATA_DIR = cfg.dataPath;}
    // lib.optionalAttrs (cfg.repoPath != null) {LEARNHARNESS_REPO = cfg.repoPath;};
  wrappedPkg =
    if env != {}
    then
      pkgs.symlinkJoin {
        name = "learnharness-wrapped";
        paths = [cfg.package];
        nativeBuildInputs = [pkgs.makeWrapper];
        postBuild = let
          wrapFlags = lib.concatStringsSep " " (
            lib.mapAttrsToList (k: v: "--set ${lib.escapeShellArg k} ${lib.escapeShellArg (toString v)}") env
          );
        in ''
          for bin in learnharness learnharness-dev; do
            if [ -e "$out/bin/$bin" ]; then
              wrapProgram "$out/bin/$bin" ${wrapFlags}
            fi
          done
        '';
      }
    else cfg.package;
in {
  options.frost.home.apps.ai.agents.learnharness = {
    enable = lib.mkEnableOption "LearnHarness AI learning agent harness";

    dataPath = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      example = "\${config.home.homeDirectory}/Documents/Notes/knowledge";
      description = ''
        Path to store LearnHarness graph ledgers, nodes, and session data.
        Sets the LH_DATA_DIR environment variable when launching.
        If null, defaults to LearnHarness's default storage.
      '';
    };

    repoPath = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      example = "\${config.home.homeDirectory}/Icebergs/Beacon";
      description = ''
        Optional path to the LearnHarness repository checkout so the desktop application
        launches seamlessly from any working directory or app launcher.
      '';
    };

    package = lib.mkOption {
      type = lib.types.package;
      default =
        if inputs ? learnharness
        then inputs.learnharness.packages.${pkgs.stdenv.hostPlatform.system}.default
        else pkgs.writeShellScriptBin "learnharness" "echo 'learnharness flake input not configured'; exit 1";
      description = "The LearnHarness desktop launcher package.";
    };
  };

  config = lib.mkIf cfg.enable {
    home.packages = [wrappedPkg];

    home.sessionVariables = lib.mkMerge [
      (lib.mkIf (cfg.dataPath != null) {
        LH_DATA_DIR = cfg.dataPath;
      })
      (lib.mkIf (cfg.repoPath != null) {
        LEARNHARNESS_REPO = cfg.repoPath;
      })
    ];
  };
}
