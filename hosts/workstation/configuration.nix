{pkgs, ...}: {
  imports = [
    ./disko.nix
    ./hardware-configuration.nix
    ./users.nix
  ];

  boot = {
    kernelParams = [];
  };

  hardware.graphics.enable = true;

  services.xserver.xkb.layout = "us";

  # Unlock gnome-keyring automatically on Airlock/greetd password login
  security.pam.services.greetd.enableGnomeKeyring = true;

  # Frost OS Modular Configuration
  frost = {
    system = {
      boot.console.keymap = "us";
      locale = {
        datetime.autoTimezone = true;
        fonts.enable = true;
        locales.locale = "en_US.UTF-8";
      };
      runtime = {
        home_manager.enable = true;
        nh = {
          enable = true;
          flake = "/home/wanderer/Frost";
        };
      };
    };

    hardware = {
      audio.pipewire = {
        enable = true;
        alsa.enable = true;
        jack.enable = true;
        pulse.enable = true;
      };
      peripherals.bluetooth.enable = true;
      power.enable = true;
    };

    network = {
      stack = {
        networking = {
          hostname = "frost-workstation";
          backend = "networkmanager";
          waitOnline = false;
        };
        firewall.enable = true;
      };
    };

    security = {
      auth.polkit = {
        enable = true;
        agent = "kde";
      };
      secrets.gnome_keyring.enable = true;
    };

    desktop = {
      dms.airlock = {
        enable = true;
        compositor = "hyprland";
        primaryOutput = null;
      };
      wms.hyprland.enable = true;
      portals = {
        xdg.enable = true;
        wormhole.enable = true;
      };
    };
  };
}
