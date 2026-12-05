{
  config,
  lib,
  inputs,
  pkgs,
  ...
}: let
  cfg = config.frost.home.apps.development.editors.nvim;
  env = config.frost.home.environment;
  envIgnores = env.ignores;

  frostLogoPng =
    pkgs.runCommand "wordmark.png" {
      nativeBuildInputs = [pkgs.resvg];
    } ''
      resvg -w 1024 "${inputs.self}/assets/wordmark.svg" $out
    '';

  nvimLaunch = pkgs.writeShellScriptBin "nvim-launch" ''
    term="''${TERMINAL:-}"
    if [ -z "$term" ]; then
      def="$(xdg-mime query default x-scheme-handler/terminal 2>/dev/null || true)"
      term="''${def%.desktop}"
    fi
    term="''${term:-foot}"

    if [ -n "''${1:-}" ] && [ -e "$1" ]; then
      if [ -d "$1" ]; then
        cd "$1" || true
        exec "$term" -e nvim
      else
        cd "$(dirname "$1")" || true
        exec "$term" -e nvim "$@"
      fi
    else
      exec "$term" -e nvim "$@"
    fi
  '';
in {
  imports = [inputs.mnw.homeManagerModules.mnw];

  options.frost.home.apps.development.editors.nvim = {
    enable = lib.mkEnableOption "Neovim";
    defaultFor = lib.mkOption {
      type = lib.types.either lib.types.bool (lib.types.listOf lib.types.str);
      default = false;
      description = "Set Neovim as XDG default (`true` for all text/code formats, or a list of MIME groups/types with optional `!` exclusions).";
    };
  };

  config = lib.mkIf cfg.enable {
    home.packages = [
      (
        if env.mutable
        then config.programs.mnw.finalPackage.devMode
        else config.programs.mnw.finalPackage
      )
      nvimLaunch
    ];

    xdg.desktopEntries.nvim = {
      name = "Neovim";
      genericName = "Text Editor";
      comment = "Edit text files";
      exec = "${nvimLaunch}/bin/nvim-launch %F";
      icon = "nvim";
      terminal = false;
      type = "Application";
      categories = ["Utility" "TextEditor" "Development"];
      mimeType = env.xdg.mimeGroups.text;
    };

    frost.home.environment.xdg.defaultApplications =
      env.xdg.mkMimeDefaults "nvim.desktop" ["text"] cfg.defaultFor;

    home.sessionVariables = {
      EDITOR = lib.mkDefault "nvim";
    } // lib.optionalAttrs (cfg.defaultFor != false && cfg.defaultFor != []) {
      VISUAL = "nvim";
    };

    programs.mnw = {
      enable = false;
      initLua = ''
        vim.g.frost_logo_svg = "${inputs.self}/assets/wordmark.svg"
        vim.g.frost_logo_png = "${frostLogoPng}"
        vim.g.frost_ignore_directories = vim.json.decode('${builtins.toJSON envIgnores.directories}')
        vim.g.frost_ignore_files = vim.json.decode('${builtins.toJSON envIgnores.files}')

        require("frost")
      '';

      extraLuaPackages = ps: [];

      extraBinPath = [
        pkgs.ripgrep
        pkgs.fd
        pkgs.chafa
        pkgs.tree-sitter
        pkgs.gcc
        pkgs.gnumake
      ];

      providers = {
        nodeJs = {
          enable = true;
          package = pkgs.nodejs_22;
        };
        python3 = {
          enable = true;
          package = pkgs.python3.withPackages (ps:
            with ps; [
              pynvim
              jupyter-client
              cairosvg
              plotly
              kaleido
              pyperclip
              nbformat
              pillow
            ]);
        };
      };
      plugins = {
        dev.frost = {
          pure = env.mkPureSource "nvim";
          impure = env.mkImpureSource "nvim";
        };
      };
    };

    programs.direnv = {
      enable = true;
      nix-direnv.enable = true;
    };
  };
}
