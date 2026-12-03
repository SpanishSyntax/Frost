{
  config,
  pkgs,
  lib,
  inputs,
  ...
}: let
  cfg = config.frost.home.apps.media.audio.subtui;
  system = pkgs.stdenv.hostPlatform.system;

  defaultPkg =
    if inputs ? subtui
    then inputs.subtui.packages.${system}.default
    else pkgs.writeShellScriptBin "subtui" "echo 'subtui flake input missing'; exit 1";
in {
  options.frost.home.apps.media.audio.subtui = {
    enable = lib.mkEnableOption "SubTUI Terminal Music Player";

    package = lib.mkOption {
      type = lib.types.package;
      default = defaultPkg;
      description = "The SubTUI package to install.";
    };
  };

  config = lib.mkIf cfg.enable {
    home.packages = [
      cfg.package
      pkgs.mpv
    ];
  };
}
