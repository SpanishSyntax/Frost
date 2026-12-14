{
  pkgs,
  config,
  lib,
  ...
}: let
  cfg = config.frost.home.apps.ai.workflows.comfyui;
  serviceArgs =
    [
      "--listen"
      cfg.service.listen
      "--port"
      (toString cfg.service.port)
    ]
    ++ cfg.extraArgs;
in {
  options.frost.home.apps.ai.workflows.comfyui = {
    enable = lib.mkEnableOption "ComfyUI modular diffusion model GUI and API";

    package = lib.mkOption {
      type = lib.types.package;
      default = pkgs.comfyui;
      description = "The ComfyUI package to install.";
    };

    extraArgs = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [];
      example = ["--cpu"];
      description = "Extra CLI arguments passed to ComfyUI when running the systemd user service.";
    };

    service = {
      enable = lib.mkEnableOption "Run ComfyUI as a local systemd user service";

      listen = lib.mkOption {
        type = lib.types.str;
        default = "127.0.0.1";
        description = "Bind address for ComfyUI HTTP server.";
      };

      port = lib.mkOption {
        type = lib.types.port;
        default = 8188;
        description = "Listen port for ComfyUI HTTP server.";
      };
    };
  };

  config = lib.mkIf cfg.enable {
    home.packages = [cfg.package];

    systemd.user.services.comfyui = lib.mkIf cfg.service.enable {
      Unit = {
        Description = "ComfyUI Diffusion GUI & API";
        After = ["network.target"];
      };
      Service = {
        ExecStart = "${lib.getExe cfg.package} ${lib.escapeShellArgs serviceArgs}";
        Restart = "on-failure";
        RestartSec = 5;
      };
      Install = {
        WantedBy = ["default.target"];
      };
    };
  };
}
