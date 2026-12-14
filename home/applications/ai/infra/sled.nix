{
  config,
  lib,
  pkgs,
  inputs,
  ...
}: let
  cfg = config.frost.home.apps.ai.infra.sled;
  sledPkg = config.programs.sled.package;
  httpArgs =
    [
      "serve"
      "--http"
      "--host"
      cfg.http.host
      "--port"
      (toString cfg.http.port)
      "--path"
      cfg.http.path
    ]
    ++ lib.optional cfg.http.stateless "--stateless";
  httpExecCmd =
    if cfg.http.tokenFile != null
    then
      toString (pkgs.writeShellScript "sled-http-wrapper" ''
        set -euo pipefail
        SLED_HTTP_TOKEN="$(cat ${lib.escapeShellArg cfg.http.tokenFile})"
        export SLED_HTTP_TOKEN
        exec ${sledPkg}/bin/sled ${lib.escapeShellArgs httpArgs}
      '')
    else "${sledPkg}/bin/sled ${lib.escapeShellArgs httpArgs}";
in {
  imports = [inputs.sled.homeManagerModules.default];

  options.frost.home.apps.ai.infra.sled = {
    enable = lib.mkEnableOption "Enable Sled Central MCP Store & Server Bridge";

    manageConfig = lib.mkOption {
      type = lib.types.bool;
      default = config.frost.home.environment.configsPath != null;
      description = ''
        Whether Home Manager should link `~/.config/sled` from `configsPath` via `mkSource`.
        When `false`, Sled is configured purely declaratively via `packs`, `tools`, and `settings`.
      '';
    };

    packs = lib.mkOption {
      type = lib.types.listOf (lib.types.enum [
        "fs"
        "git"
        "system"
        "docker"
        "systemd"
        "nixos"
        "network"
        "dev"
      ]);
      default = [];
      description = ''
        Capability packs enabled in Sled when using pure declarative mode (`configsPath = null`).
        Defaults to empty (zero-trust: no tools exposed until explicitly whitelisted).
      '';
    };

    tools = lib.mkOption {
      type = lib.types.nullOr (lib.types.listOf lib.types.str);
      default = null;
      example = ["ls" "cat" "grep" "git_status" "docker_ps" "journalctl"];
      description = ''
        Specific atomic MCP tools to enable when using pure declarative mode (`configsPath = null`).
      '';
    };

    settings = lib.mkOption {
      type = lib.types.attrs;
      default = {};
      description = ''
        Additional TOML settings merged into `~/.config/sled/sled.toml` when `configsPath = null`.
      '';
    };

    http = {
      enable = lib.mkEnableOption "Run Sled MCP server as a local Streamable HTTP systemd user daemon";

      host = lib.mkOption {
        type = lib.types.str;
        default = "127.0.0.1";
        description = "Bind address for Sled Streamable HTTP server.";
      };

      port = lib.mkOption {
        type = lib.types.port;
        default = 8765;
        description = "Listen port for Sled Streamable HTTP server.";
      };

      path = lib.mkOption {
        type = lib.types.str;
        default = "/mcp";
        description = "HTTP endpoint path for Sled Streamable HTTP server.";
      };

      stateless = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = "Run Sled Streamable HTTP server in stateless mode.";
      };

      tokenFile = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
        example = "/run/secrets/sled_http_token";
        description = "Optional path to a file containing a Bearer token for SLED_HTTP_TOKEN.";
      };
    };
  };

  config = lib.mkIf cfg.enable {
    programs.sled = {
      enable = true;
      packs =
        if cfg.manageConfig
        then null
        else cfg.packs;
      tools =
        if cfg.manageConfig
        then null
        else cfg.tools;
      settings =
        if cfg.manageConfig
        then {}
        else cfg.settings;
    };

    xdg.configFile."sled" = lib.mkIf cfg.manageConfig {
      source = config.frost.home.environment.mkSource "sled";
      recursive = true;
    };

    systemd.user.services.sled-mcp = lib.mkIf cfg.http.enable {
      Unit = {
        Description = "Sled MCP Streamable HTTP Server";
        After = ["network.target"];
      };
      Service = {
        ExecStart = httpExecCmd;
        Restart = "on-failure";
        RestartSec = 3;
      };
      Install = {
        WantedBy = ["default.target"];
      };
    };
  };
}
