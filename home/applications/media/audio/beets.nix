{
  config,
  pkgs,
  lib,
  ...
}: let
  cfg = config.frost.home.apps.media.audio.beets;
in {
  options.frost.home.apps.media.audio.beets.enable = lib.mkEnableOption "Cozy Audiobook reader";

  config = lib.mkIf cfg.enable {
    home.packages = [
      pkgs.beets
    ];
  };
}
