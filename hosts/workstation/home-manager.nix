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
      home.sessionPath = [
        "$HOME/.local/bin"
      ];
    };
  };
}
