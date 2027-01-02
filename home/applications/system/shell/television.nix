{
  config,
  lib,
  ...
}: let
  cfg = config.frost.home.apps.system.shell.television;
in {
  options.frost.home.apps.system.shell.television = {
    enable = lib.mkEnableOption "Television fuzzy finder TUI (tv)";
  };

  config = lib.mkIf cfg.enable {
    programs.television = {
      enable = true;
      enableZshIntegration = lib.mkDefault (config.frost.home.apps.system.shell.zsh.enable or false);
    };
  };
}
