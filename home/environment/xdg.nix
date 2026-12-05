{
  config,
  pkgs,
  lib,
  ...
}: let
  cfg = config.frost.home.environment.xdg;

  mimeGroups = {
    browser = [
      "text/html"
      "x-scheme-handler/http"
      "x-scheme-handler/https"
      "x-scheme-handler/about"
      "x-scheme-handler/unknown"
    ];

    terminal = [
      "x-scheme-handler/terminal"
    ];

    fileManager = [
      "inode/directory"
    ];

    pdf = [
      "application/pdf"
      "application/oxps"
    ];

    ebook = [
      "application/epub+zip"
      "application/x-fictionbook+xml"
    ];

    image = [
      "image/png"
      "image/jpeg"
      "image/jpg"
      "image/webp"
      "image/gif"
      "image/svg+xml"
    ];

    video = [
      "video/mp4"
      "video/x-matroska"
      "video/webm"
      "video/quicktime"
      "video/x-msvideo"
    ];

    archive = [
      "application/zip"
      "application/x-tar"
      "application/gzip"
      "application/x-xz"
      "application/x-7z-compressed"
      "application/vnd.rar"
    ];

    text = [
      "text/plain"
      "application/x-zerosize"
      "text/x-chdr"
      "text/x-csrc"
      "text/x-c++hdr"
      "text/x-c++src"
      "text/x-go"
      "text/x-java"
      "text/x-javascript"
      "text/x-julia"
      "text/x-lua"
      "text/x-nix"
      "text/x-python"
      "text/rustsrc"
      "text/x-sh"
      "text/markdown"
      "text/x-tex"
      "text/x-typst"
      "application/toml"
      "application/yaml"
      "text/x-nginx-conf"
    ];
  };

  expandGroups = items:
    lib.unique (lib.concatMap (g: mimeGroups.${g} or [g]) items);

  mkMimeDefaults = desktopId: defaultGroups: setting: let
    resolved =
      if builtins.isBool setting
      then
        if setting
        then expandGroups defaultGroups
        else []
      else let
        split = lib.partition (lib.hasPrefix "!") setting;
        excludes = expandGroups (map (lib.removePrefix "!") split.right);
        includes =
          if split.wrong == []
          then expandGroups defaultGroups
          else expandGroups split.wrong;
      in
        lib.subtractLists excludes includes;
  in
    lib.genAttrs resolved (_: [desktopId]);

  conflicts =
    lib.filterAttrs (_: apps: builtins.length (lib.unique apps) > 1) cfg.defaultApplications;
in {
  options.frost.home.environment.xdg = {
    enable = lib.mkEnableOption "XDG";

    mimeGroups = lib.mkOption {
      type = lib.types.attrsOf (lib.types.listOf lib.types.str);
      default = mimeGroups;
      readOnly = true;
      description = "Canonical MIME-type groups shared across Frost application modules.";
    };

    mkMimeDefaults = lib.mkOption {
      type = lib.types.raw;
      default = mkMimeDefaults;
      readOnly = true;
      description = "Helper `desktopId -> defaultGroups -> defaultFor -> attrsOf (listOf str)` for registering XDG default applications.";
    };

    defaultApplications = lib.mkOption {
      type = lib.types.attrsOf (lib.types.listOf lib.types.str);
      default = {};
      description = "Dynamically aggregated XDG default MIME applications contributed by enabled app modules.";
    };
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = conflicts == {};
        message = ''
          Conflicting XDG MIME defaults declared via `defaultFor`:
          ${lib.concatStringsSep "\n" (lib.mapAttrsToList (mime: apps: "  - ${mime}: ${lib.concatStringsSep ", " (lib.unique apps)}") conflicts)}
          Narrow one app's `defaultFor` list (e.g. `defaultFor = ["pdf"]` or `defaultFor = ["!ebook"]`).
        '';
      }
    ];

    home.packages = with pkgs; [
      xdg-user-dirs
      xdg-user-dirs-gtk
      xdg-utils
    ];

    xdg = {
      enable = true;
      userDirs = {
        enable = true;
        createDirectories = true;
      };

      mimeApps = {
        enable = true;
        defaultApplications = cfg.defaultApplications;
      };
    };
  };
}
