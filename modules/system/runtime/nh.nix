{
  config,
  lib,
  pkgs,
  inputs ? {},
  ...
}: let
  cfg = config.frost.system.runtime.nh;

  hmUsers = lib.attrValues (config.home-manager.users or {});
  usesAutofirma = lib.any (
    u: let
      a = u.frost.home.apps.office.tools.autofirma or {};
    in
      (a.enable or false) || (a.configuradorFnmt.enable or false) || (a.dnieRemote.enable or false)
  ) hmUsers;

  # Pin only the heavy core nixpkgs / home-manager source trees actually used by this host
  # (never iterate all flake inputs, which would force fetching unused lazy inputs like flox/hermes).
  pinnedInputPaths = lib.unique (
    lib.optional (inputs ? nixpkgs) inputs.nixpkgs.outPath
    ++ lib.optional (inputs ? nixpkgs-unstable) inputs.nixpkgs-unstable.outPath
    ++ lib.optional (inputs ? home-manager) inputs.home-manager.outPath
    ++ lib.optional (usesAutofirma && inputs ? autofirma-nix && inputs.autofirma-nix ? inputs && inputs.autofirma-nix.inputs ? nixpkgs)
      inputs.autofirma-nix.inputs.nixpkgs.outPath
    ++ lib.optional (inputs ? tapes && inputs.tapes ? inputs && inputs.tapes.inputs ? nixpkgs)
      inputs.tapes.inputs.nixpkgs.outPath
    ++ lib.optional (inputs ? tapes-deck && inputs.tapes-deck ? inputs && inputs.tapes-deck.inputs ? nixpkgs)
      inputs.tapes-deck.inputs.nixpkgs.outPath
  );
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

      keepFlakeInputs = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Pin active flake input source trees in system.extraDependencies so `nh clean` does not delete them and force re-downloading nixpkgs during eval.";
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

    system.extraDependencies = lib.mkIf cfg.clean.keepFlakeInputs pinnedInputPaths;

    # NixOS asserts that `nix.gc.automatic` and `programs.nh.clean.enable` cannot both be true.
    nix.gc.automatic = lib.mkIf cfg.clean.enable (lib.mkForce false);
  };
}
