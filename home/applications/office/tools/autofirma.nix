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
  anyEnabled = cfg.enable || cfg.configuradorFnmt.enable || cfg.dnieRemote.enable;
in {
  imports = [
    inputs.autofirma-nix.homeManagerModules.default
  ];

  options.frost.home.apps.office.tools.autofirma = {
    enable = lib.mkEnableOption "AutoFirma signing app and Firefox integration";
    configuradorFnmt = {
      enable = lib.mkEnableOption "Configurador FNMT (for requesting/renewing FNMT certificates via fnmtcr://)";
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

  config = lib.mkMerge [
    # AutoFirma signing app (independent toggle)
    # Uses autofirma-nix's own pre-evaluated packages so they stay decoupled from Frost's nixpkgs updates.
    (lib.mkIf cfg.enable {
      programs.autofirma = {
        enable = true;
        package = autofirmaPkgs.autofirma;
        firefoxIntegration.profiles = {
          default = {
            enable = true;
          };
        };
      };
    })

    # Configurador FNMT (independent toggle; only needed when requesting/renewing FNMT certs)
    (lib.mkIf cfg.configuradorFnmt.enable {
      programs.configuradorfnmt =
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
        };
    })

    # DNIeRemote smartphone NFC DNIe reader (independent toggle; upstream deb links EOL OpenSSL 1.1)
    (lib.mkIf cfg.dnieRemote.enable {
      programs.dnieremote =
        {
          enable = true;
        }
        // (
          if cfg.dnieRemote.package != null
          then {package = cfg.dnieRemote.package;}
          else lib.optionalAttrs (autofirmaPkgs ? dnieremote) {package = autofirmaPkgs.dnieremote;}
        );
    })

    # Shared Firefox PKCS#11 / profile setup whenever any FNMT/e-signature tool is enabled
    (lib.mkIf anyEnabled {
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
    })
  ];
}
