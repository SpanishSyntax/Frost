{
  pkgs,
  config,
  lib,
  host,
  inputs,
  ...
}: let
  cfg = config.frost.home.apps.office.tools.autofirma;
  autofirmaPkgs = inputs.autofirma-nix.packages.${pkgs.stdenv.hostPlatform.system};
in {
  imports = [
    inputs.autofirma-nix.homeManagerModules.default
  ];

  options.frost.home.apps.office.tools.autofirma = {
    enable = lib.mkEnableOption "Autofirma feature set";
    configuradorFnmt = {
      enable = lib.mkEnableOption "Configurador FNMT (opt-in; only needed for requesting/renewing FNMT certificates via fnmtcr://)";
    };
    dnieRemote = {
      enable = lib.mkEnableOption "DNIeRemote smartphone NFC DNIe reader (requires legacy OpenSSL 1.1)";
      package = lib.mkOption {
        type = lib.types.nullOr lib.types.package;
        default = null;
        description = "Optional custom `dnieremote` package when `dnieRemote.enable = true`.";
      };
    };
  };

  config = lib.mkIf cfg.enable {
    # Enable AutoFirma with Firefox integration
    # Use autofirma-nix's own pre-evaluated packages so they stay completely
    # decoupled from Frost's nixpkgs updates.
    programs.autofirma = {
      enable = true;
      package = autofirmaPkgs.autofirma;
      firefoxIntegration.profiles = {
        default = {
          enable = true;
        };
      };
    };

    # DNIeRemote for using smartphone as DNIe reader (opt-in; upstream deb links EOL OpenSSL 1.1)
    programs.dnieremote = lib.mkIf cfg.dnieRemote.enable ({
        enable = true;
      }
      // (
        if cfg.dnieRemote.package != null
        then {package = cfg.dnieRemote.package;}
        else lib.optionalAttrs (autofirmaPkgs ? dnieremote) {package = autofirmaPkgs.dnieremote;}
      ));

    # FNMT certificate configurator (opt-in; only needed when requesting/renewing FNMT certs)
    programs.configuradorfnmt = lib.mkIf cfg.configuradorFnmt.enable (
      {
        enable = true;
        firefoxIntegration.profiles = {
          default = {
            enable = true;
          };
        };
      }
      // lib.optionalAttrs (autofirmaPkgs ? configuradorfnmt) {
        package = autofirmaPkgs.configuradorfnmt;
      }
    );

    # Configure Firefox
    programs.firefox = {
      policies = {
        SecurityDevices =
          {
            "OpenSC PKCS11" = "${pkgs.opensc}/lib/opensc-pkcs11.so";
          }
          // lib.optionalAttrs cfg.dnieRemote.enable {
            "DNIeRemote" = "${config.programs.dnieremote.finalPackage}/lib/libdnieremotepkcs11.so";
          };
      };
      profiles.default = {
        id = 0;
      };
    };
  };
}
