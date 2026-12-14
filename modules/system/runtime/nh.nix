{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.frost.system.runtime.nh;
in {
  options.frost.system.runtime.nh = {
    enable = lib.mkEnableOption "nh (Yet another Nix CLI helper with bundled nom & nvd)";

    package = lib.mkOption {
      type = lib.types.package;
      default = pkgs.nh;
      description = "The nh package to install.";
    };

    flake = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      example = "/home/usurper/Glacier";
      description = "Default flake path exported as NH_FLAKE.";
    };

    clean = {
      enable = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = "Enable periodic garbage collection via `nh clean all` (disables `nix.gc.automatic` to avoid NixOS assertion conflicts).";
      };

      dates = lib.mkOption {
        type = lib.types.str;
        default = "weekly";
        description = "Systemd calendar interval for `nh clean all`.";
      };

      extraArgs = lib.mkOption {
        type = lib.types.str;
        default = "--keep-since 7d --keep 5";
        description = "Extra arguments passed to `nh clean all`.";
      };
    };
  };

  config = lib.mkIf cfg.enable {
    programs.nh = {
      enable = true;
      inherit (cfg) package flake;
      clean = {
        inherit (cfg.clean) enable dates extraArgs;
      };
    };

    # NixOS asserts that `nix.gc.automatic` and `programs.nh.clean.enable` cannot both be true.
    nix.gc.automatic = lib.mkIf cfg.clean.enable (lib.mkForce false);
  };
}
