{
  config,
  pkgs,
  inputs,
  lib,
  ...
}: let
  cfg = config.frost.home.apps.ai.workflows.flox;
in {
  options.frost.home.apps.ai.workflows.flox = {
    enable = lib.mkEnableOption "Flox";
  };

  config = lib.mkIf cfg.enable {
    home.packages = [
      inputs.flox.packages.${pkgs.stdenv.hostPlatform.system}.default
    ];
    home.sessionVariables = {
      FLOX_DISABLE_TELEMETRY = "1";
    };
  };
}
