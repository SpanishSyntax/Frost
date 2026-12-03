{
  config,
  pkgs,
  lib,
  ...
}: let
  cfg = config.frost.home.apps.development.langs.go;
in {
  options.frost.home.apps.development.langs.go.enable = lib.mkEnableOption "Go language support";

  config = lib.mkIf cfg.enable {
    home.packages = [
      pkgs.gopls # Brain
      (lib.lowPrio pkgs.gotools) # Janitor (goimports); lowPrio avoids bin/play collision with sox
      pkgs.go-tools # Diagnostics (staticcheck)
      pkgs.golangci-lint # Diagnostics
    ];
  };
}
