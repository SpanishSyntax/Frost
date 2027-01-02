{pkgs, ...}: {
  home.packages = with pkgs; [
    btop
    glib # gsettings (used by Caelestia Hyprland cursor setup)
    gtk3 # gtk-launch (used by Caelestia pathpicker & Wormhole AppChooser)
    libnotify # notify-send
  ];

  frost.home = {
    environment = {
      fonts.enable = true;
      gtk.enable = true;
      xdg.enable = true;
    };

    desktop = {
      shells.caelestia = {
        enable = true;
        manageHypr = true;
      };
      tools.caelestia_cli.enable = true;
    };

    apps = {
      development = {
        editors.nvim = {
          enable = true;
          defaultFor = true;
        };
        langs = {
          bash.enable = true;
          nix.enable = true;
        };
        tools.git = {
          enable = true;
          userName = "Wanderer";
          userEmail = "wanderer@frost.local";
          signByDefault = false;
        };
      };

      graphics = {
        viewers.gnome_image_viewer = {
          enable = true;
          defaultFor = true;
        };
      };

      media = {
        audio.pwvucontrol.enable = true;
      };

      network = {
        browsers.firefox = {
          enable = true;
          defaultFor = true;
        };
        remote.dnsutils.enable = true;
      };

      settings = {
        desktop.nwg_look.enable = true;
        security.gnome_seahorse.enable = true;
      };

      system = {
        core = {
          bluetooth.enable = true;
          usbutils.enable = true;
          zip.enable = true;
        };
        desktop = {
          atlas = {
            enable = true;
            defaultFor = true;
          };
          gnome_file_roller = {
            enable = true;
            defaultFor = true;
          };
        };
        shell = {
          bat.enable = true;
          curl.enable = true;
          eza.enable = true;
          fastfetch.enable = true;
          file.enable = true;
          fzf.enable = true;
          jq.enable = true;
          kitty = {
            enable = true;
            defaultFor = true;
          };
          ripgrep.enable = true;
          starship.enable = true;
          tmux.enable = true;
          tree.enable = true;
          wget.enable = true;
          zoxide.enable = true;
          zsh = {
            enable = true;
            autostartFastfetch = true;
          };
        };
      };

      utility = {
        accessories.calculator.enable = true;
      };
    };
  };
}
