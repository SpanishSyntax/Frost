{
  config,
  pkgs,
  lib,
  ...
}: let
  cfg = config.frost.home.apps.development.langs.latex;
in {
  options.frost.home.apps.development.langs.latex.enable = lib.mkEnableOption "Latex support";

  config = lib.mkIf cfg.enable {
    home.packages = [
      pkgs.texlab # LSP
      pkgs.tex-fmt # Formatter
      (pkgs.texlive.combine {
        inherit (pkgs.texlive) scheme-minimal chktex;
      }) # Linter (used natively by texlab)
    ];
  };
}
