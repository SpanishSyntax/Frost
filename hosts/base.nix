{
  lib,
  pkgs,
  inputs,
  stateVersion,
  ...
}: {
  imports = [
    inputs.disko.nixosModules.disko
    ../modules/modules.nix
  ];
  environment.systemPackages = with pkgs; [
    nix-tree # Great for auditing package bloat on the server
  ];

  system.stateVersion = stateVersion;
  system.autoUpgrade.enable = true;
  system.autoUpgrade.allowReboot = false;

  nix.gc.automatic = true;
  nix.gc.dates = "weekly";
  nix.gc.options = "--delete-older-than 7d";
  nix.gc.randomizedDelaySec = "45min";

  nix.settings = {
    experimental-features = [
      "nix-command"
      "flakes"
    ];
    trusted-users = ["root" "@wheel"];
    auto-optimise-store = true;
    max-jobs = "auto";

    extra-substituters = [
      # "https://hyprland.cachix.org"
      "https://glacier.cachix.org"
      "https://nix-community.cachix.org"
      "https://tapes.cachix.org"
      "https://cache.flox.dev"
    ];
    extra-trusted-public-keys = [
      # "hyprland.cachix.org-1:a7pgxzMz7+chwVL3/pzj6jIBMioiJM7ypFP8PwtkuGc="
      "glacier.cachix.org-1:FsFpCwnVLYKA5n4ZFGMRkO/HNkM4I8dlOLetUlFoVfI="
      "nix-community.cachix.org-1:mB9FSh9qf2dCimDSUo8Zy7bkq5CX+/rkCWyvRCYg3Fs="
      "tapes.cachix.org-1:7kG+f53cmbxxASjiOPF9il5CQbNOVtgm676ld0lwP7U="
      "flox-cache-public-1:7F4OyH7ZCnFhcze3fJdfyXYLQw/aV7GEed86nQ7IsOs="
    ];
  };

  users.mutableUsers = lib.mkDefault false;
}
