{
  stateVersion,
  lib,
  config,
  ...
}: {
  config = lib.mkIf config.frost.system.runtime.home_manager.enable {
    home-manager.users.wanderer = {
      imports = [../../home/users/wanderer.nix];
      home.username = "wanderer";
      home.homeDirectory = "/home/wanderer";
      home.stateVersion = stateVersion;
      # Mutable out-of-store dotfiles by default on starter workstation (so GUI apps
      # like Caelestia Settings can save cleanly). Set to `null` for pure in-store mode.
      frost.home.environment.configsPath = lib.mkDefault "/home/wanderer/Frost/configs/home";
      home.sessionPath = [
        "$HOME/.local/bin"
      ];
    };
  };
}
