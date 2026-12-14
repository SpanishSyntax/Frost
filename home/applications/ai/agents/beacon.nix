{
  pkgs,
  config,
  lib,
  inputs,
  wrapBin,
  ...
}: let
  cfg = config.frost.home.apps.ai.agents.beacon;
  env =
    lib.optionalAttrs (cfg.dataPath != null) {LH_DATA_DIR = cfg.dataPath;}
    // lib.optionalAttrs (cfg.repoPath != null) {LEARNHARNESS_REPO = cfg.repoPath;};
  envExports = lib.concatStringsSep "\n" (
    lib.mapAttrsToList (k: v: ''export ${k}="${toString v}"'') env
  );
  wrappedMain = wrapBin pkgs {
    pkg = cfg.package;
    name = "beacon";
    target = "learnharness";
    displayName = "Beacon";
    inherit env;
  };
  wrappedPkg = pkgs.symlinkJoin {
    name = "beacon-wrapped";
    paths = [
      (pkgs.writeShellScriptBin "beacon-dev" ''
        ${envExports}
        exec ${cfg.package}/bin/learnharness-dev "$@"
      '')
      wrappedMain
    ];
    postBuild = ''
      rm -f "$out/bin/learnharness-dev"
    '';
  };
in {
  options.frost.home.apps.ai.agents.beacon = {
    enable = lib.mkEnableOption "Beacon AI learning agent harness";

    dataPath = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      example = "\${config.home.homeDirectory}/Documents/Notes/knowledge";
      description = ''
        Path to store Beacon graph ledgers, nodes, and session data.
        Sets the LH_DATA_DIR environment variable when launching.
        If null, defaults to Beacon's default storage.
      '';
    };

    repoPath = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      example = "\${config.home.homeDirectory}/Icebergs/Beacon";
      description = ''
        Optional path to the Beacon repository checkout so the desktop application
        launches seamlessly from any working directory or app launcher.
      '';
    };

    package = lib.mkOption {
      type = lib.types.package;
      default =
        if inputs ? beacon
        then inputs.beacon.packages.${pkgs.stdenv.hostPlatform.system}.default
        else pkgs.writeShellScriptBin "learnharness" "echo 'beacon flake input not configured'; exit 1";
      description = "The Beacon desktop launcher package.";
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
