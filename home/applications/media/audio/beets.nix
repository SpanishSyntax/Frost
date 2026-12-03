{
  config,
  pkgs,
  lib,
  ...
}: let
  cfg = config.frost.home.apps.media.audio.beets;
  mpdCfg = config.frost.home.apps.media.audio.mpd;
  yamlFormat = pkgs.formats.yaml {};

  excludeArgs = lib.concatMapStringsSep " " (p: "--exclude=${lib.escapeShellArg p}") cfg.walkmanSync.excludes;

  sync-walkman = pkgs.writeShellApplication {
    name = "sync-walkman";
    runtimeInputs = [
      pkgs.rsync
      pkgs.coreutils
    ];
    text = ''
      SRC="${cfg.musicDir}"
      DEST_OVERRIDE="${lib.optionalString (cfg.walkmanSync.mountPoint != null) cfg.walkmanSync.mountPoint}"
      TARGET_SUBDIR="${cfg.walkmanSync.targetSubdir}"
      DRY_RUN=false
      DELETE=false
      EXTRA_ARGS=()

      usage() {
        cat <<EOF
      Usage: sync-walkman [OPTIONS] [-- RSYNC_FLAGS...]

      Syncs your Beets music library ($SRC) to a USB Mass Storage DAP (e.g. Sony NW-A55).
      Automatically detects mounted drives containing a '$TARGET_SUBDIR/' folder under /run/media/\$USER.

      Options:
        -n, --dry-run       Preview transfers without modifying the device
            --delete        Remove tracks on the device that are no longer in source
        -s, --src PATH      Override source music directory (default: $SRC)
        -d, --dest PATH     Explicit Walkman mount root or target folder
        -h, --help          Show this help message
      EOF
        exit 0
      }

      while [ "$#" -gt 0 ]; do
        case "$1" in
          -h|--help)
            usage
            ;;
          -n|--dry-run)
            DRY_RUN=true
            shift
            ;;
          --delete)
            DELETE=true
            shift
            ;;
          -s|--src)
            SRC="$2"
            shift 2
            ;;
          -d|--dest)
            DEST_OVERRIDE="$2"
            shift 2
            ;;
          --)
            shift
            while [ "$#" -gt 0 ]; do
              EXTRA_ARGS+=("$1")
              shift
            done
            break
            ;;
          *)
            EXTRA_ARGS+=("$1")
            shift
            ;;
        esac
      done

      if [ ! -d "$SRC" ]; then
        echo "Error: Source directory '$SRC' does not exist." >&2
        exit 1
      fi

      resolve_dest() {
        local candidate="$1"
        if [ -d "$candidate/$TARGET_SUBDIR" ]; then
          printf '%s\n' "$candidate/$TARGET_SUBDIR"
        else
          printf '%s\n' "$candidate"
        fi
      }

      DEST=""
      if [ -n "$DEST_OVERRIDE" ]; then
        DEST="$(resolve_dest "$DEST_OVERRIDE")"
      else
        candidates=()
        shopt -s nullglob
        for base in "/run/media/''${USER:-$(id -un)}" "/media/''${USER:-$(id -un)}"; do
          [ -d "$base" ] || continue
          for mnt in "$base"/*; do
            [ -d "$mnt/$TARGET_SUBDIR" ] && candidates+=("$mnt/$TARGET_SUBDIR")
          done
        done

        if [ "''${#candidates[@]}" -eq 0 ]; then
          echo "Error: No mounted device with a '$TARGET_SUBDIR/' folder found under /run/media/''${USER:-$(id -un)}." >&2
          echo "Plug in your Walkman (USB storage mode) or specify --dest PATH." >&2
          exit 1
        elif [ "''${#candidates[@]}" -eq 1 ]; then
          DEST="''${candidates[0]}"
        else
          echo "Multiple Walkman / DAP storage targets detected:"
          for i in "''${!candidates[@]}"; do
            avail=$(df -h --output=avail "''${candidates[$i]}" | tail -n 1 | tr -d ' ')
            printf '  [%d] %s (%s free)\n' "$((i + 1))" "''${candidates[$i]}" "$avail"
          done
          if [ -t 0 ]; then
            printf 'Select target [1-%d]: ' "''${#candidates[@]}"
            read -r choice
            if [[ "$choice" =~ ^[0-9]+$ ]] && [ "$choice" -ge 1 ] && [ "$choice" -le "''${#candidates[@]}" ]; then
              DEST="''${candidates[$((choice - 1))]}"
            else
              echo "Invalid selection." >&2
              exit 1
            fi
          else
            echo "Pass --dest PATH to choose non-interactively." >&2
            exit 1
          fi
        fi
      fi

      if [ ! -d "$DEST" ]; then
        echo "Error: Destination '$DEST' does not exist." >&2
        exit 1
      fi

      RSYNC_FLAGS=(
        -rtv
        --modify-window=2
        --no-perms
        --no-owner
        --no-group
        --omit-dir-times
        --info=progress2
        ${excludeArgs}
      )
      $DRY_RUN && RSYNC_FLAGS+=(--dry-run)
      $DELETE && RSYNC_FLAGS+=(--delete)

      echo "Syncing: $SRC/ -> $DEST/"
      $DRY_RUN && echo "(dry-run mode: no files will be modified)"

      rsync "''${RSYNC_FLAGS[@]}" ''${EXTRA_ARGS+"''${EXTRA_ARGS[@]}"} "$SRC/" "$DEST/"

      if ! $DRY_RUN; then
        echo "Flushing USB write buffers..."
        sync
        echo "Done! Safe to eject."
      fi
    '';
  };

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

    walkmanSync = {
      enable = lib.mkEnableOption "sync-walkman rsync helper for USB Mass Storage DAPs (e.g. Sony NW-A55)";

      mountPoint = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
        example = "/run/media/usurper/WALKMAN";
        description = "Optional fixed mount path (auto-detects under /run/media/$USER/* when null).";
      };

      targetSubdir = lib.mkOption {
        type = lib.types.str;
        default = "MUSIC";
        description = "Subdirectory on the mounted device where music is stored.";
      };

      excludes = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        default = [
          "_inbox/"
          "Soulseek/"
          "lost+found/"
          ".stfolder/"
          ".stignore"
          "*.zip"
        ];
        description = "Patterns excluded when syncing to the device.";
      };
    };
  };

  config = lib.mkIf cfg.enable (lib.mkMerge [
    {
      xdg.dataFile."beets/.keep".text = "";
      home.packages = lib.optional cfg.walkmanSync.enable sync-walkman;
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
