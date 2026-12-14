{
  pkgs,
  config,
  lib,
  ...
}: let
  cfg = config.frost.home.apps.ai.infra.cliproxyapi;
  yamlFormat = pkgs.formats.yaml {};

  baseConfig =
    {
      config-version = 8;
      auth-dir = cfg.authDir;
      server = {
        inherit (cfg) host port;
      };
      management = {
        allow-remote = false;
        secret-key = "";
      };
      access = {
        api-keys = cfg.apiKeys;
      };
    };

  mergedConfig = lib.recursiveUpdate baseConfig cfg.extraConfig;
  configFile = yamlFormat.generate "cliproxyapi-config.yaml" mergedConfig;
in {
  options.frost.home.apps.ai.infra.cliproxyapi = {
    enable = lib.mkEnableOption "CLIProxyAPI local OpenAI/Gemini/Claude/Codex/Antigravity model router";

    package = lib.mkOption {
      type = lib.types.package;
      default = pkgs.cliproxyapi;
      description = "The cliproxyapi package to use.";
    };

    host = lib.mkOption {
      type = lib.types.str;
      default = "127.0.0.1";
      description = "Host address where cliproxyapi listens.";
    };

    port = lib.mkOption {
      type = lib.types.port;
      default = 8317;
      description = "Port where cliproxyapi listens.";
    };

    authDir = lib.mkOption {
      type = lib.types.str;
      default = "${config.home.homeDirectory}/.cli-proxy-api";
      description = "Directory where OAuth credentials and KV state are stored.";
    };

    apiKeys = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [];
      description = "Optional client API keys required to call the local proxy (empty allows unauthenticated localhost requests).";
    };

    extraConfig = lib.mkOption {
      type = lib.types.attrs;
      default = {};
      description = "Extra YAML settings recursively merged into generated cliproxyapi config.yaml.";
    };
  };

  config = lib.mkIf cfg.enable {
    home.packages = [cfg.package];

    xdg.configFile."cliproxyapi/config.yaml".source = configFile;

    systemd.user.services.cliproxyapi = {
      Unit = {
        Description = "CLIProxyAPI (Local OpenAI-Compatible Multi-Provider Router)";
        After = ["network-online.target"];
        Wants = ["network-online.target"];
        X-Restart-Triggers = ["${configFile}"];
      };
      Service = {
        Type = "simple";
        ExecStartPre = "${pkgs.coreutils}/bin/mkdir -p ${lib.escapeShellArg cfg.authDir}";
        ExecStart = "${lib.getExe cfg.package} -config ${configFile}";
        Restart = "on-failure";
        RestartSec = 3;
        TimeoutStopSec = 10;
      };
      Install = {
        WantedBy = ["default.target"];
      };
    };
  };
}
