{
  config,
  lib,
  pkgs,
  inputs,
  ...
}: let
  cfg = config.frost.home.desktop.tools.borealis;
  system = pkgs.stdenv.hostPlatform.system;
  tomlFormat = pkgs.formats.toml {};

  defaultPkg =
    if inputs ? borealis
    then inputs.borealis.packages.${system}.default
    else pkgs.writeShellScriptBin "borealis" "echo 'borealis input missing'; exit 1";

  defaultWallpapers =
    if inputs ? borealis && (inputs.borealis.packages.${system} or {}) ? wallpapers
    then inputs.borealis.packages.${system}.wallpapers
    else null;

  finalSettings =
    lib.recursiveUpdate {
      general = {
        target = cfg.target;
        policy = cfg.policy;
        cooldown = cfg.cooldown;
      };
    }
    cfg.settings;

  resolvedDirs =
    (lib.optional (cfg.includeDefaultWallpapers && cfg.wallpapersPackage != null) cfg.wallpapersPackage)
    ++ (lib.optional (cfg.wallpaperDir != null) cfg.wallpaperDir)
    ++ cfg.extraWallpaperDirs;

  dirArgs =
    if resolvedDirs == []
    then "-d ${config.home.homeDirectory}/.local/share/wallpapers"
    else lib.concatMapStringsSep " " (d: "-d ${toString d}") resolvedDirs;

  # When manageConfig = true, let ~/.config/borealis/borealis.toml own target/policy
  # so `borealis policy` / `borealis target` edits take effect immediately.
  runtimeFlags =
    if cfg.manageConfig
    then ""
    else " -t ${cfg.target} -p ${cfg.policy}";
in {
  options.frost.home.desktop.tools.borealis = {
    enable = lib.mkEnableOption "Borealis atmospheric wallpaper decision engine";

    package = lib.mkOption {
      type = lib.types.package;
      default = defaultPkg;
      description = "The Borealis package to use.";
    };

    wallpapersPackage = lib.mkOption {
      type = lib.types.nullOr lib.types.package;
      default = defaultWallpapers;
      description = "Optional bundled wallpapers package to index when `includeDefaultWallpapers = true`.";
    };

    includeDefaultWallpapers = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Whether to include Borealis's bundled curated wallpapers.";
    };

    wallpaperDir = lib.mkOption {
      type = lib.types.nullOr (lib.types.either lib.types.path lib.types.str);
      default = null;
      description = "Primary wallpaper directory (defaults to bundled wallpapers or ~/.local/share/wallpapers).";
    };

    extraWallpaperDirs = lib.mkOption {
      type = lib.types.listOf (lib.types.either lib.types.path lib.types.str);
      default = [];
      description = "Additional user wallpaper directories to index.";
    };

    target = lib.mkOption {
      type = lib.types.enum ["auto" "caelestia" "awww" "swww" "hyprpaper" "command" "none"];
      default = "auto";
      description = "Output target preset (`auto` uses Caelestia Shell when running, otherwise falls back to `awww`).";
    };

    policy = lib.mkOption {
      type = lib.types.enum ["adaptive" "mirror" "contrary" "palette"];
      default = "adaptive";
      description = "Wallpaper selection policy strategy.";
    };

    cooldown = lib.mkOption {
      type = lib.types.int;
      default = 120;
      description = "Minimum seconds between automatic `borealis apply` switches.";
    };

    settings = lib.mkOption {
      type = tomlFormat.type;
      default = {};
      description = "Extra TOML settings merged into `~/.config/borealis/borealis.toml` when `manageConfig = false`.";
    };

    manageConfig = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = ''
        Whether Home Manager should link `~/.config/borealis` from `configsPath` via `mkSource`.
        When `false`, declarative `settings` are generated into `~/.config/borealis/borealis.toml`.
      '';
    };

    timer = {
      enable = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Whether to periodically trigger `borealis apply` via a systemd user timer (0 MB idle RAM).";
      };

      interval = lib.mkOption {
        type = lib.types.str;
        default = "10m";
        description = "Systemd timer interval (e.g. `10m`, `15m`).";
      };
    };
  };

  config = lib.mkIf cfg.enable {
    home.packages =
      [cfg.package]
      ++ lib.optional ((cfg.target == "awww" || cfg.target == "auto") && (pkgs ? awww)) pkgs.awww
      ++ lib.optional (cfg.target == "swww" && (pkgs ? swww)) pkgs.swww;

    xdg.configFile = lib.mkMerge [
      (lib.mkIf cfg.manageConfig {
        "borealis" = {
          source = config.frost.home.environment.mkSource "borealis";
          recursive = true;
        };
      })
      (lib.mkIf (!cfg.manageConfig) {
        "borealis/borealis.toml".source = tomlFormat.generate "borealis.toml" finalSettings;
      })
    ];

    systemd.user.services.borealis = lib.mkIf cfg.timer.enable {
      Unit = {
        Description = "Borealis Atmospheric Wallpaper Apply";
        After = ["graphical-session.target" "caelestia.service"];
        ConditionEnvironment = "!XDG_CURRENT_DESKTOP=GNOME";
      };
      Service = {
        Type = "oneshot";
        EnvironmentFile = "-%t/uwsm/env_session.conf";
        ExecStart = "${cfg.package}/bin/borealis ${dirArgs}${runtimeFlags} apply";
      };
    };

    systemd.user.timers.borealis = lib.mkIf cfg.timer.enable {
      Unit = {
        Description = "Borealis Periodic Wallpaper Timer";
        PartOf = ["graphical-session.target"];
      };
      Timer = {
        OnStartupSec = "15s";
        OnUnitActiveSec = cfg.timer.interval;
        Unit = "borealis.service";
      };
      Install = {
        WantedBy = ["graphical-session.target"];
      };
    };
  };
}
