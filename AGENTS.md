# Frost NixOS & Home Manager Architecture Conventions

When generating or modifying Nix modules in `~/Frost` (the reusable NixOS/Home Manager module library):

- **Flake & Fleet Separation**: `flake.nix` is the central source of truth. Keep `~/Frost` reusable and host-agnostic; host-specific toggles, secrets, and live dotfiles belong in `~/Glacier` (`hosts/`, `users/`, `configs/`). Do not write host-specific monolithic inline configs inside Frost modules.
- **Directory Hierarchy**:
  - System modules: `modules/`
  - User applications: `home/applications/<category>/<tool>.nix`
  - User services: `home/services/<service>.nix`
  - Starter fallback configs: `configs/home/<app>/`, `configs/system/<app>/`
- **Out-of-Store Symlinking (`mkSource` / `configsPath`)**:
  Follow Frost's standard `configsPath` / `config.frost.home.environment.mkSource` pattern so hosts can switch cleanly between live out-of-store dotfiles and pure flake-store links:
  ```nix
  mkSource = sub: config.frost.home.environment.mkSource "<app>/${sub}";
  ```
  Or when exposing a module-local `configsPath` option:
  ```nix
  configsPath = lib.mkOption {
    type = lib.types.nullOr lib.types.str;
    default = config.frost.home.environment.configsPath;
    description = "Path to configs for out-of-store symlinking. Set null for pure flake store.";
  };
  ```
  ```nix
  source =
    if cfg.configsPath != null
    then config.lib.file.mkOutOfStoreSymlink "${cfg.configsPath}/<app>/..."
    else "${inputs.self}/configs/home/<app>/...";
  ```
- **State & Syncthing Awareness**: Respect Syncthing sync rules and ignore patterns defined in `home/services/syncthing.nix` and `home/environment/ignores.nix`.
- **Verification**: Validate module changes with `gateway` `sled` `nix_flake_check` before committing.
