{
  config,
  pkgs,
  lib,
  ...
}: let
  cfg = config.frost.home.apps.media.audio.beets;
  mpdCfg = config.frost.home.apps.media.audio.mpd;
  yamlFormat = pkgs.formats.yaml {};

  defaultSettings = {
    directory = cfg.musicDir;
    library = cfg.libraryFile;

    import = {
      copy = true;
      move = false;
      write = true;
      resume = "ask";
      incremental = true;
      quiet_fallback = "skip";
      timid = false;
      log = "${config.xdg.dataHome}/beets/import.log";
    };

    plugins = [
      "badfiles"
      "chroma"
      "duplicates"
      "embedart"
      "fetchart"
      "fromfilename"
      "ftintitle"
      "info"
      "lastgenre"
      "lyrics"
      "missing"
      "replaygain"
      "scrub"
      "unimported"
    ];

    fetchart = {
      auto = true;
      minwidth = 500;
      sources = ["filesystem" "coverart" "itunes" "amazon" "albumart"];
    };

    embedart = {
      auto = true;
      ifempty = false;
    };

    replaygain = {
      auto = true;
      backend = "ffmpeg";
      overwrite = false;
    };

    scrub.auto = true;

    lastgenre = {
      auto = true;
      source = "album";
    };

    paths = {
      default = "$albumartist/$album%aunique{}/$track $title";
      singleton = "Non-Album/$artist/$title";
      comp = "Compilations/$album%aunique{}/$track $title";
    };
  };
in {
  options.frost.home.apps.media.audio.beets = {
    enable = lib.mkEnableOption "Beets Music Library Manager & Tagger";

    package = lib.mkPackageOption pkgs "beets" {};

    musicDir = lib.mkOption {
      type = lib.types.str;
      default =
        if mpdCfg.enable
        then mpdCfg.musicDir
        else "${config.home.homeDirectory}/Music";
      description = "Root directory of the organized music library (syncs with MPD when enabled).";
    };

    libraryFile = lib.mkOption {
      type = lib.types.str;
      default = "${config.xdg.dataHome}/beets/library.db";
      description = "Path to the Beets SQLite library database.";
    };

    mpdUpdate = lib.mkOption {
      type = lib.types.bool;
      default = mpdCfg.enable;
      description = "Automatically trigger an MPD library update after `beet import` (via `mpdupdate`).";
    };

    manageConfig = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = ''
        Whether Home Manager should link `~/.config/beets` from `configsPath` via `mkSource`.
        When `false`, Beets is configured declaratively via `programs.beets` and `settings`.
      '';
    };

    settings = lib.mkOption {
      type = yamlFormat.type;
      default = {};
      description = "Extra YAML settings merged into `~/.config/beets/config.yaml` when `manageConfig = false`.";
    };
  };

  config = lib.mkIf cfg.enable (lib.mkMerge [
    {
      xdg.dataFile."beets/.keep".text = "";
    }

    (lib.mkIf cfg.manageConfig {
      home.packages = [cfg.package];

      xdg.configFile."beets" = {
        source = config.frost.home.environment.mkSource "beets";
        recursive = true;
      };
    })

    (lib.mkIf (!cfg.manageConfig) {
      programs.beets = {
        enable = true;
        inherit (cfg) package;

        mpdIntegration = {
          enableUpdate = cfg.mpdUpdate;
        };

        settings = lib.recursiveUpdate defaultSettings cfg.settings;
      };
    })
  ]);
}
