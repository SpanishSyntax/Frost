{
  config,
  pkgs,
  lib,
  ...
}: let
  cfg = config.frost.system.locale.fonts;
in {
  options.frost.system.locale.fonts = {
    enable = lib.mkEnableOption "Fonts";

    x11FontDir.enable = lib.mkEnableOption "legacy X11 fontDir (note: overrides xwayland default_font_path and triggers a local xwayland build)";

    microsoftFonts.enable = lib.mkEnableOption "unfree Microsoft corefonts and vista-fonts (downloaded and extracted locally)";
  };

  config = lib.mkIf cfg.enable {
    fonts = {
      packages = with pkgs;
        [
          inter
          material-symbols

          libertinus
          source-serif
          source-sans
          source-code-pro
          eb-garamond
          merriweather
          recursive

          liberation_ttf

          noto-fonts
          noto-fonts-cjk-sans
          noto-fonts-cjk-serif
          noto-fonts-color-emoji

          dejavu_fonts
          gyre-fonts
        ]
        ++ lib.optionals cfg.microsoftFonts.enable [
          corefonts
          vista-fonts
        ];

      fontDir.enable = lib.mkIf cfg.x11FontDir.enable true;

      fontconfig = {
        enable = true;

        defaultFonts = {
          sansSerif = [
            "Inter"
            "Arimo"
            "Noto Sans"
          ];

          serif = [
            "Libertinus Serif"
            "Tinos"
            "Noto Serif"
          ];

          monospace = [
            "Iosevka"
            "Noto Sans Mono"
          ];

          emoji = [
            "Noto Color Emoji"
          ];
        };
      };
    };

    # Keep xwayland on the pre-built cache.nixos.org binary even when services.flatpak enables fonts.fontDir
    programs.xwayland.defaultFontPath = lib.mkIf (!cfg.x11FontDir.enable) (lib.mkDefault "");
  };
}
