{
  pkgs,
  config,
  lib,
  host,
  inputs,
  ...
}: let
  cfg = config.frost.home.apps.office.tools.autofirma;
in {
  imports = [
    inputs.autofirma-nix.homeManagerModules.default
  ];

  options.frost.home.apps.office.tools.autofirma = {
    enable = lib.mkEnableOption "Autofirma feature set";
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
    # Use autofirma-nix's own pre-evaluated package so its Maven FOD hashes stay
    # decoupled from Frost's nixpkgs updates and hit nix-community.cachix.org.
    programs.autofirma = {
      enable = true;
      package = inputs.autofirma-nix.packages.${pkgs.stdenv.hostPlatform.system}.autofirma;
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
      // lib.optionalAttrs (cfg.dnieRemote.package != null) {
        package = cfg.dnieRemote.package;
      });

    # FNMT certificate configurator
    programs.configuradorfnmt = {
      enable = true;
      firefoxIntegration.profiles = {
        default = {
          enable = true;
        };
      };
    };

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
