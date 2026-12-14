{
  pkgs,
  config,
  lib,
  inputs,
  ...
}: let
  cfg = config.frost.home.apps.ai.agents.openclaw;
in {
  options.frost.home.apps.ai.agents.openclaw = {
    enable = lib.mkEnableOption "OpenClaw autonomous AI assistant";

    allowInsecure = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = ''
        Permit installing `openclaw` despite nixpkgs marking it insecure
        (prompt-injection exposure when parsing untrusted content with full host access).
      '';
    };

    package = lib.mkOption {
      type = lib.types.package;
      default =
        if cfg.allowInsecure
        then
          (import inputs.nixpkgs {
            inherit (pkgs.stdenv.hostPlatform) system;
            config = {
              allowUnfree = true;
              allowInsecurePredicate = pkg: lib.getName pkg == "openclaw";
            };
          }).openclaw
        else pkgs.openclaw;
      description = "The OpenClaw package to install.";
    };
  };

  config = lib.mkIf cfg.enable {
    home.packages = [cfg.package];
  };
}
