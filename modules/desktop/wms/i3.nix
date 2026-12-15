{
  config,
  lib,
  ...
}: let
  cfg = config.frost.desktop.wms.i3;
in {
  options.frost.desktop.wms.i3 = {
    enable = lib.mkEnableOption "i3 tiling X11 window manager";
  };

  config = lib.mkIf cfg.enable {
    services.xserver = {
      enable = true;
      windowManager.i3.enable = true;
    };
  };
}
