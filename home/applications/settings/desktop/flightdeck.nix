{
  config,
  lib,
  pkgs,
  inputs,
  ...
}: let
  cfg = config.frost.home.apps.settings.desktop.flightdeck;
  pkg =
    if inputs ? flightdeck
    then inputs.flightdeck.packages.${pkgs.stdenv.hostPlatform.system}.default
    else pkgs.writeShellScriptBin "flightdeck" "echo 'flightdeck input missing'; exit 1";
in {
  options.frost.home.apps.settings.desktop.flightdeck = {
    enable = lib.mkEnableOption "FlightDeck Hyprland configuration manager";
    package = lib.mkOption {
      type = lib.types.package;
      default = pkg;
      description = "The FlightDeck package to use.";
    };
  };

  config = lib.mkIf cfg.enable {
    home.packages = [cfg.package];
  };
}
