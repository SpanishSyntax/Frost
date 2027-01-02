{
  config,
  lib,
  ...
}: let
  cfg = config.frost.home.apps.development.tools.nix_search_tv;
in {
  options.frost.home.apps.development.tools.nix_search_tv = {
    enable = lib.mkEnableOption "nix-search-tv fuzzy TUI for searching nixpkgs, NixOS, and Home Manager";

    indexes = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [
        "nixpkgs"
        "nixos"
        "home-manager"
      ];
      description = "Indexes queried by nix-search-tv.";
    };
  };

  config = lib.mkIf cfg.enable {
    frost.home.apps.system.shell.television.enable = lib.mkDefault true;

    programs.nix-search-tv = {
      enable = true;
      enableTelevisionIntegration = true;
      settings = {
        inherit (cfg) indexes;
      };
    };

    home.shellAliases = {
      ns = "tv nix-search-tv";
    };
  };
}
