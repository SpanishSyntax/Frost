{
  config,
  lib,
  ...
}: let
  cfg = config.frost.home.apps.system.shell.btop;
in {
  options.frost.home.apps.system.shell.btop = {
    enable = lib.mkEnableOption "btop resource monitor";
  };

  config = lib.mkIf cfg.enable {
    programs.btop.enable = true;
  };
}
