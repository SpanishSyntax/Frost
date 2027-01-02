{pkgs, ...}: {
  imports = [./home-manager.nix];
  programs.zsh.enable = true;

  # Starter workstation allows changing passwords imperatively with `passwd` right after install.
  # Switch to `false` + SOPS hashedPasswordFile when moving to a private fleet repo.
  users.mutableUsers = true;

  users.users.root = {
    initialPassword = "frost";
  };

  users.users.wanderer = {
    isNormalUser = true;
    createHome = true;
    description = "Wanderer";
    extraGroups = [
      "wheel"
      "networkmanager"
      "video"
      "audio"
      "render"
    ];
    shell = pkgs.zsh;
    initialPassword = "frost";
  };
}
