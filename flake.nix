{
  description = "Frost - Modular, Declarative NixOS Starter Framework";
  inputs = {
    # Nix packages

    nixpkgs.url = "github:nixos/nixpkgs/nixos-26.11";
    nixpkgs-unstable.url = "github:nixos/nixpkgs/nixos-unstable";
    home-manager = {
      url = "github:nix-community/home-manager/release-26.11";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    flake-utils.url = "github:numtide/flake-utils";

    #################################################################
    # Other package managers
    #################################################################

    flox = {
      url = "github:flox/flox";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    nix-flatpak = {
      url = "github:gmodena/nix-flatpak/?ref=latest";
    };

    # System

    disko = {
      url = "github:nix-community/disko";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    impermanence = {
      url = "github:nix-community/impermanence";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    #################################################################
    # Security
    #################################################################

    sops-nix = {
      url = "github:Mic92/sops-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    autofirma-nix = {
      url = "github:nix-community/autofirma-nix";
    };

    #################################################################
    # Virtualization
    #################################################################

    compose2nix = {
      url = "github:aksiksi/compose2nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    microvm = {
      url = "github:microvm-nix/microvm.nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    #################################################################
    # Desktop
    #################################################################

    mnw = {
      url = "github:Gerg-L/mnw";
    };

    tapes = {
      url = "github:futurekismo-oss/tapes";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    tapes-deck = {
      url = "github:LilaccFlowerr/tapes-deck";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.tapes.follows = "tapes";
    };

    featured-tapes = {
      url = "github:futurekismo-oss/featured-tapes";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.flake-utils.follows = "flake-utils";
      inputs.caelestia-shell.follows = "caelestia-shell";
      inputs.m3shapes.follows = "m3shapes";
    };

    quickshell = {
      url = "github:quickshell-mirror/quickshell";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    m3shapes = {
      url = "github:soramanew/m3shapes";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    caelestia-lib = {
      url = "github:caelestia-dots/lib";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    caelestia-cli = {
      url = "github:caelestia-dots/cli";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.caelestia-shell.follows = "";
      inputs.caelestia-lib.follows = "caelestia-lib";
    };

    caelestia-shell = {
      url = "github:SpanishSyntax/caelestia-shell";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.quickshell.follows = "quickshell";
      inputs.caelestia-cli.follows = "caelestia-cli";
      inputs.caelestia-lib.follows = "caelestia-lib";
    };

    caelestia-dots = {
      url = "github:caelestia-dots/caelestia/unstable";
      flake = false;
    };

    airlock = {
      url = "github:SpanishSyntax/Airlock";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.m3shapes.follows = "m3shapes";
    };

    atlas = {
      url = "github:SpanishSyntax/Atlas";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    flightdeck = {
      url = "github:SpanishSyntax/FlightDeck";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.m3shapes.follows = "m3shapes";
    };

    stowaway = {
      url = "github:SpanishSyntax/Stowaway";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    wormhole = {
      url = "github:SpanishSyntax/Wormhole";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    #################################################################
    # Icebergs
    #################################################################

    barograph = {
      url = "github:SpanishSyntax/Barograph";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.flake-utils.follows = "flake-utils";
      inputs.prism.follows = "prism";
    };

    basecamp = {
      url = "github:SpanishSyntax/Basecamp";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.flake-utils.follows = "flake-utils";
      inputs.prism.follows = "prism";
    };

    borealis = {
      url = "github:SpanishSyntax/Borealis";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.flake-utils.follows = "flake-utils";
      inputs.prism.follows = "prism";
    };

    goggles = {
      url = "github:SpanishSyntax/Goggles";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.flake-utils.follows = "flake-utils";
      inputs.prism.follows = "prism";
    };

    lantern = {
      url = "github:SpanishSyntax/Lantern";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.flake-utils.follows = "flake-utils";
      inputs.prism.follows = "prism";
      inputs.barograph.follows = "barograph";
    };

    prism = {
      url = "github:SpanishSyntax/Prism";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.flake-utils.follows = "flake-utils";
    };

    rime = {
      url = "github:SpanishSyntax/Rime";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.flake-utils.follows = "flake-utils";
      inputs.prism.follows = "prism";
    };

    searchlight = {
      url = "github:SpanishSyntax/Searchlight";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.flake-utils.follows = "flake-utils";
      inputs.prism.follows = "prism";
    };

    sled = {
      url = "github:SpanishSyntax/Sled";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.flake-utils.follows = "flake-utils";
      inputs.prism.follows = "prism";
    };

    snowpack = {
      url = "github:SpanishSyntax/Snowpack";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.flake-utils.follows = "flake-utils";
      inputs.prism.follows = "prism";
    };

    skald = {
      url = "github:SpanishSyntax/Skald";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.flake-utils.follows = "flake-utils";
      inputs.prism.follows = "prism";
    };

    #################################################################
    # AI
    #################################################################

    learnharness = {
      url = "github:SpanishSyntax/learnharness";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.flake-utils.follows = "flake-utils";
    };

    antigravity-nix = {
      url = "github:jacopone/antigravity-nix";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.flake-utils.follows = "flake-utils";
    };

    colab-mcp = {
      url = "github:googlecolab/colab-mcp";
      flake = false;
    };

    notebooklm-mcp-cli = {
      url = "github:jacob-bd/gemini-notebook-mcp-cli";
      flake = false;
    };

    hermes-agent = {
      url = "github:NousResearch/hermes-agent";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    hermes-webui = {
      url = "github:nesquena/hermes-webui";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    #################################################################
    # Browsers
    #################################################################

    zen-browser = {
      url = "github:0xc000022070/zen-browser-flake";
      inputs = {
        nixpkgs.follows = "nixpkgs";
        home-manager.follows = "home-manager";
      };
    };

    #################################################################
    # Music
    #################################################################

    spicetify-nix = {
      url = "github:Gerg-L/spicetify-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    subtui = {
      url = "github:MattiaPun/SubTUI";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = {...} @ inputs: let
    inherit (inputs.nixpkgs) lib;
    stateVersion = "26.05";

    helpers = import ./lib/helpers {inherit lib inputs stateVersion;};
    inherit (helpers) mkSystem mkHome wrapBin;
  in {
    lib = {
      inherit mkSystem mkHome wrapBin;
      inherit (helpers) getFiles helpers;
    };

    nixosModules = {
      default = {...}: {
        imports = [
          ./modules/modules.nix
          ./hosts/base.nix
          ./hosts/boot.nix
        ];
      };
      frost = inputs.self.nixosModules.default;
    };

    homeManagerModules = {
      default = ./home/home.nix;
      frost = inputs.self.homeManagerModules.default;
    };

    nixosConfigurations = {
      workstation = mkSystem {host = "workstation";};
      server = mkSystem {host = "server";};
    };

    homeConfigurations = {
      frost = mkHome {
        username = "frost";
        host = "frost";
      };
    };

    packages.x86_64-linux = let
      system = "x86_64-linux";
      pkgs = inputs.nixpkgs.legacyPackages.${system};
      installer = import ./installer {inherit pkgs inputs;};
    in {
      frost-install = installer.frostInstall;
      frost-recover = installer.frostRecover;
      default = installer.frostInstall;

      # Pre-built cache targets (pushed to https://glacier.cachix.org by CI)
      quickshell = inputs.quickshell.packages.${system}.default;
      quickshell-unwrapped = inputs.quickshell.packages.${system}.default.unwrapped;
      caelestia-shell = inputs.caelestia-shell.packages.${system}.with-cli;
      airlock = inputs.airlock.packages.${system}.default;
      atlas = inputs.atlas.packages.${system}.default;
      flightdeck = inputs.flightdeck.packages.${system}.default;
      stowaway = inputs.stowaway.packages.${system}.default;
      wormhole = inputs.wormhole.packages.${system}.default;
      learnharness = inputs.learnharness.packages.${system}.default;
      tapes = inputs.tapes.packages.${system}.default;
      tapes-deck = inputs.tapes-deck.packages.${system}.default;

      barograph = inputs.barograph.packages.${system}.default;
      basecamp = inputs.basecamp.packages.${system}.default;
      borealis = inputs.borealis.packages.${system}.default;
      goggles = inputs.goggles.packages.${system}.default;
      lantern = inputs.lantern.packages.${system}.default;
      prism = inputs.prism.packages.${system}.default;
      rime = inputs.rime.packages.${system}.default;
      searchlight = inputs.searchlight.packages.${system}.default;
      skald = inputs.skald.packages.${system}.default;
      sled = inputs.sled.packages.${system}.default;
      snowpack = inputs.snowpack.packages.${system}.default;
    };

    apps.x86_64-linux = let
      pkgs = inputs.nixpkgs.legacyPackages.x86_64-linux;
      installer = import ./installer {inherit pkgs inputs;};
    in {
      default = {
        type = "app";
        program = "${installer.frostInstall}/bin/frost-install";
      };
      install = {
        type = "app";
        program = "${installer.frostInstall}/bin/frost-install";
      };
      recover = {
        type = "app";
        program = "${installer.frostRecover}/bin/frost-recover";
      };
    };
  };
}
