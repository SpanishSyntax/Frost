{
  config,
  inputs,
  lib,
  pkgs,
  ...
}: let
  cfg = config.frost.home.apps.ai.infra.mcp;
  yamlFormat = pkgs.formats.yaml {};

  colabMcpWrapper = pkgs.writeShellApplication {
    name = "colab-mcp";
    runtimeInputs = [pkgs.uv pkgs.python3 pkgs.xdg-utils];
    text = ''
      exec uvx --from ${inputs.colab-mcp} colab-mcp "$@"
    '';
  };

  notebooklmMcpBin = pkgs.writeShellApplication {
    name = "notebooklm-mcp";
    runtimeInputs = [pkgs.uv pkgs.python3];
    text = ''
      exec uvx --from ${inputs.notebooklm-mcp-cli} notebooklm-mcp "$@"
    '';
  };

  notebooklmCliBin = pkgs.writeShellApplication {
    name = "nlm";
    runtimeInputs = [pkgs.uv pkgs.python3 pkgs.xdg-utils];
    text = ''
      exec uvx --from ${inputs.notebooklm-mcp-cli} nlm "$@"
    '';
  };

  notebooklmMcpPkg = pkgs.symlinkJoin {
    name = "notebooklm-mcp-cli";
    paths = [notebooklmMcpBin notebooklmCliBin];
    meta.mainProgram = "notebooklm-mcp";
  };

  postgresMcpWrapper = pkgs.writeShellApplication {
    name = "postgres-mcp";
    runtimeInputs = [pkgs.uv pkgs.python3];
    text = ''
      exec uvx postgres-mcp "$@"
    '';
  };

  formatArg = arg:
    if builtins.match "[A-Za-z0-9_./:=+-]+" arg != null
    then arg
    else lib.escapeShellArg arg;

  mkStdioBackend = {
    cmd,
    args ? [],
    description,
    env ? {},
  }:
    {
      command =
        if args == []
        then cmd
        else "${cmd} ${lib.concatStringsSep " " (map formatArg args)}";
      inherit description;
      enabled = true;
    }
    // lib.optionalAttrs (env != {}) {inherit env;};

  builtinCatalog = {
    sled = {
      pkg = null; # installed by frost.home.apps.ai.infra.sled
      cmd = "sled";
      defaultEnable = config.frost.home.apps.ai.infra.sled.enable;
      defaultArgs = ["serve"];
      description = "Sled atomic host/ops & Icebergs MCP bridge";
    };
    nixos = {
      pkg = pkgs.mcp-nixos;
      cmd = lib.getExe pkgs.mcp-nixos;
      defaultEnable = true;
      defaultArgs = [];
      description = "NixOS, nixpkgs, Home Manager, FlakeHub, and Noogle search";
    };
    context7 = {
      pkg = pkgs.context7-mcp;
      cmd = lib.getExe pkgs.context7-mcp;
      defaultEnable = true;
      defaultArgs = [];
      description = "Live versioned library and framework documentation";
    };
    fetch = {
      pkg = pkgs.mcp-server-fetch;
      cmd = lib.getExe pkgs.mcp-server-fetch;
      defaultEnable = true;
      defaultArgs = [];
      description = "Web page fetching and markdown conversion";
    };
    colab = {
      pkg = colabMcpWrapper;
      cmd = lib.getExe colabMcpWrapper;
      defaultEnable = false;
      defaultDirect = true;
      defaultArgs = [];
      description = "Google Colab interactive browser notebook bridge";
    };
    notebooklm = {
      pkg = notebooklmMcpPkg;
      cmd = lib.getExe notebooklmMcpPkg;
      defaultEnable = false;
      defaultDirect = false;
      defaultArgs = [];
      description = "Google NotebookLM notebooks, sources, research, and Studio generation";
    };
    filesystem = {
      pkg = pkgs.mcp-server-filesystem;
      cmd = lib.getExe pkgs.mcp-server-filesystem;
      defaultEnable = false;
      defaultArgs = [config.home.homeDirectory];
      description = "Filesystem MCP server scoped to allowed directories";
    };
    git = {
      pkg = pkgs.mcp-server-git;
      cmd = lib.getExe pkgs.mcp-server-git;
      defaultEnable = false;
      defaultArgs = [];
      description = "Git repository inspection and operations";
    };
    memory = {
      pkg = pkgs.mcp-server-memory;
      cmd = lib.getExe pkgs.mcp-server-memory;
      defaultEnable = false;
      defaultArgs = [];
      description = "Persistent knowledge-graph memory server";
    };
    sequentialThinking = {
      pkg = pkgs.mcp-server-sequential-thinking;
      cmd = lib.getExe pkgs.mcp-server-sequential-thinking;
      defaultEnable = false;
      defaultArgs = [];
      description = "Structured step-by-step reasoning server";
    };
    time = {
      pkg = pkgs.mcp-server-time;
      cmd = lib.getExe pkgs.mcp-server-time;
      defaultEnable = false;
      defaultArgs = [];
      description = "Time and timezone conversion tools";
    };
    playwright = {
      pkg = pkgs.playwright-mcp;
      cmd = lib.getExe pkgs.playwright-mcp;
      defaultEnable = false;
      defaultArgs = [];
      description = "Playwright browser automation and debugging";
    };
    firefoxDevtools = {
      pkg = pkgs.firefox-devtools-mcp;
      cmd = lib.getExe pkgs.firefox-devtools-mcp;
      defaultEnable = false;
      defaultArgs = [];
      description = "Firefox DevTools browser automation";
    };
    pdf = {
      pkg = pkgs.pdf-mcp;
      cmd = lib.getExe pkgs.pdf-mcp;
      defaultEnable = false;
      defaultArgs = [];
      description = "Large PDF inspection without context overflow";
    };
    markitdown = {
      pkg = pkgs.markitdown-mcp;
      cmd = lib.getExe pkgs.markitdown-mcp;
      defaultEnable = false;
      defaultArgs = [];
      description = "Convert documents and Office files to Markdown";
    };
    codebaseMemory = {
      pkg = pkgs.codebase-memory-mcp;
      cmd = lib.getExe pkgs.codebase-memory-mcp;
      defaultEnable = false;
      defaultArgs = [];
      description = "Persistent codebase knowledge-graph indexer";
    };
    github = {
      pkg = pkgs.github-mcp-server;
      cmd = lib.getExe pkgs.github-mcp-server;
      defaultEnable = false;
      defaultArgs = ["stdio"];
      description = "Official GitHub MCP server (PRs, issues, repos)";
    };
    postgres = {
      pkg = postgresMcpWrapper;
      cmd = lib.getExe postgresMcpWrapper;
      defaultEnable = false;
      defaultArgs = ["--access-mode=restricted"];
      description = "Read-only PostgreSQL/PostGIS MCP server (requires DATABASE_URI in env/envFiles)";
    };
  };

  mkBuiltinServerOption = name: spec: {
    enable = lib.mkOption {
      type = lib.types.bool;
      default = spec.defaultEnable;
      description = "Install and enable the `${name}` MCP backend (${spec.description}).";
    };

    direct = lib.mkOption {
      type = lib.types.bool;
      default = spec.defaultDirect or false;
      description = "Expose `${name}` directly via `programs.mcp.servers` instead of routing it through `mcp-gateway.service` (required for interactive browser-paired servers like `colab`).";
    };

    args = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = spec.defaultArgs;
      description = "CLI arguments passed to `${name}`.";
    };

    env = lib.mkOption {
      type = lib.types.attrsOf lib.types.str;
      default = {};
      description = "Environment variables passed to `${name}` (supports `\${VAR}` from `envFiles`).";
    };
  };

  extraServerSubmodule = lib.types.submodule {
    options = {
      enable = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Whether this backend is enabled in `gateway.yaml`.";
      };

      package = lib.mkOption {
        type = lib.types.nullOr lib.types.package;
        default = null;
        description = "Optional Nix package to install on `PATH` for this backend.";
      };

      command = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
        description = "Stdio command line (e.g. `uvx ...`, `npx -y ...`, or binary path).";
      };

      http_url = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
        description = "Remote Streamable HTTP / SSE MCP endpoint URL.";
      };

      a2a_url = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
        description = "Optional A2A agent endpoint URL.";
      };

      description = lib.mkOption {
        type = lib.types.str;
        default = "";
        description = "Short backend description shown by `mcp-gateway`.";
      };

      env = lib.mkOption {
        type = lib.types.attrsOf lib.types.str;
        default = {};
        description = "Environment variables for this backend.";
      };
    };
  };

  routingProfileSubmodule = lib.types.submodule {
    options = {
      description = lib.mkOption {
        type = lib.types.str;
        default = "";
        description = "Human-readable profile description shown by `gateway_list_profiles`.";
      };

      allow_backends = lib.mkOption {
        type = lib.types.nullOr (lib.types.listOf lib.types.str);
        default = null;
        description = "Optional glob list of allowed backend server names.";
      };

      deny_backends = lib.mkOption {
        type = lib.types.nullOr (lib.types.listOf lib.types.str);
        default = null;
        description = "Optional glob list of denied backend server names (evaluated after `allow_backends`).";
      };

      allow_tools = lib.mkOption {
        type = lib.types.nullOr (lib.types.listOf lib.types.str);
        default = null;
        description = "Optional glob list of allowed tool names.";
      };

      deny_tools = lib.mkOption {
        type = lib.types.nullOr (lib.types.listOf lib.types.str);
        default = null;
        description = "Optional glob list of denied tool names (evaluated after `allow_tools`).";
      };
    };
  };

  builtinBackends =
    lib.concatMapAttrs (
      name: spec: let
        scfg = cfg.servers.${name};
      in
        lib.optionalAttrs (scfg.enable && !scfg.direct) {
          ${name} = mkStdioBackend {
            inherit (spec) cmd description;
            inherit (scfg) args env;
          };
        }
    )
    builtinCatalog;

  builtinDirectServers =
    lib.concatMapAttrs (
      name: spec: let
        scfg = cfg.servers.${name};
      in
        lib.optionalAttrs (scfg.enable && scfg.direct) {
          ${name} =
            {
              command = spec.cmd;
            }
            // lib.optionalAttrs (scfg.args != []) {inherit (scfg) args;}
            // lib.optionalAttrs (scfg.env != {}) {inherit (scfg) env;};
        }
    )
    builtinCatalog;

  extraBackends =
    lib.concatMapAttrs (
      name: scfg:
        lib.optionalAttrs scfg.enable {
          ${name} =
            {
              enabled = true;
            }
            // lib.optionalAttrs (scfg.command != null) {inherit (scfg) command;}
            // lib.optionalAttrs (scfg.http_url != null) {inherit (scfg) http_url;}
            // lib.optionalAttrs (scfg.a2a_url != null) {inherit (scfg) a2a_url;}
            // lib.optionalAttrs (scfg.description != "") {inherit (scfg) description;}
            // lib.optionalAttrs (scfg.env != {}) {inherit (scfg) env;};
        }
    )
    cfg.extraServers;

  builtinPackages =
    lib.concatLists (
      lib.mapAttrsToList (
        name: spec:
          lib.optional (cfg.servers.${name}.enable && spec.pkg != null) spec.pkg
      )
      builtinCatalog
    );

  extraPackages =
    lib.concatLists (
      lib.mapAttrsToList (
        _: scfg:
          lib.optional (scfg.enable && scfg.package != null) scfg.package
      )
      cfg.extraServers
    );

  renderedProfiles =
    lib.mapAttrs (
      _: pcfg:
        {inherit (pcfg) description;}
        // lib.optionalAttrs (pcfg.allow_backends != null) {inherit (pcfg) allow_backends;}
        // lib.optionalAttrs (pcfg.deny_backends != null) {inherit (pcfg) deny_backends;}
        // lib.optionalAttrs (pcfg.allow_tools != null) {inherit (pcfg) allow_tools;}
        // lib.optionalAttrs (pcfg.deny_tools != null) {inherit (pcfg) deny_tools;}
    )
    cfg.routingProfiles;

  useSops = cfg.sopsFile != null;

  baseGatewayConfig =
    {
      server = {
        inherit (cfg) host port;
      };
      auth =
        if useSops
        then {
          enabled = true;
          bearer_token = config.sops.placeholder."mcp_gateway_admin_token";
          single_user = true;
          public_paths = [
            "/health"
            "/mcp"
          ];
        }
        else {
          enabled = false;
        };
      cache = {
        enabled = cfg.responseCache;
      };
      meta_mcp = {
        enabled = true;
        cache_tools = cfg.cacheTools;
      };
      backends = builtinBackends // extraBackends;
    }
    // lib.optionalAttrs (cfg.envFiles != []) {
      env_files = cfg.envFiles;
    }
    // lib.optionalAttrs (cfg.routingProfiles != {}) {
      routing_profiles = renderedProfiles;
      default_routing_profile = cfg.defaultRoutingProfile;
    };

  gatewayConfig = lib.recursiveUpdate baseGatewayConfig cfg.extraConfig;
  gatewayConfigFile = yamlFormat.generate "mcp-gateway.yaml" gatewayConfig;
  activeGatewayConfigPath =
    if useSops
    then config.sops.templates."mcp-gateway.yaml".path
    else "${gatewayConfigFile}";
in {
  options.frost.home.apps.ai.infra.mcp = {
    enable = lib.mkEnableOption "Unified declarative MCP hub via mcp-gateway + Home Manager programs.mcp";

    package = lib.mkOption {
      type = lib.types.package;
      default = pkgs.mcp-gateway;
      description = "The mcp-gateway package to use.";
    };

    host = lib.mkOption {
      type = lib.types.str;
      default = "127.0.0.1";
      description = "Host address where mcp-gateway listens.";
    };

    port = lib.mkOption {
      type = lib.types.port;
      default = 39400;
      description = "Port where mcp-gateway listens.";
    };

    cacheTools = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Whether `meta_mcp.cache_tools` is enabled in generated `gateway.yaml`.";
    };

    responseCache = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Whether `cache.enabled` (tool-call response caching) is enabled. Defaults to `false` so mutating/build tools (e.g. `snowpack_build`) never return stale results.";
    };

    sopsFile = lib.mkOption {
      type = lib.types.nullOr lib.types.path;
      default = null;
      description = ''
        Optional SOPS YAML file containing `mcp_gateway_admin_token` to enable admin dashboard
        (`/ui`) and management authentication while keeping `/health` and `/mcp` public locally.
      '';
    };

    envFiles = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [];
      example = ["/run/secrets/mcp.env"];
      description = "Optional env/sops-nix secret files loaded by `mcp-gateway` for `\${VAR}` interpolation.";
    };

    extraConfig = lib.mkOption {
      type = lib.types.attrs;
      default = {};
      description = "Extra top-level YAML settings recursively merged into generated `gateway.yaml`.";
    };

    directServers = lib.mkOption {
      type = lib.types.attrsOf lib.types.anything;
      default = {};
      description = "Optional additional MCP servers exposed directly via `programs.mcp.servers` alongside `gateway`.";
    };

    servers = lib.mapAttrs mkBuiltinServerOption builtinCatalog;

    extraServers = lib.mkOption {
      type = lib.types.attrsOf extraServerSubmodule;
      default = {};
      description = "Additional per-host/per-user MCP backends (Nix packages, `uvx`/`npx`, or remote `http_url`).";
    };

    defaultRoutingProfile = lib.mkOption {
      type = lib.types.str;
      default = "default";
      description = "Default `mcp-gateway` routing profile applied to new sessions when `routingProfiles` is non-empty.";
    };

    routingProfiles = lib.mkOption {
      type = lib.types.attrsOf routingProfileSubmodule;
      default = {};
      description = "Named session routing profiles (`routing_profiles` in `gateway.yaml`) selectable via `gateway_set_profile`.";
    };
  };

  config = lib.mkIf cfg.enable {
    programs.mcp = {
      enable = true;
      servers =
        {
          gateway = {
            url = "http://${cfg.host}:${toString cfg.port}/mcp";
          };
        }
        // builtinDirectServers
        // cfg.directServers;
    };

    home.packages =
      [cfg.package]
      ++ builtinPackages
      ++ extraPackages;

    sops.secrets."mcp_gateway_admin_token" = lib.mkIf useSops {
      sopsFile = cfg.sopsFile;
      format = "yaml";
    };

    sops.templates."mcp-gateway.yaml" = lib.mkIf useSops {
      mode = "0400";
      file = gatewayConfigFile;
    };

    home.sessionVariables.MCP_GATEWAY_CONFIG = "${config.xdg.configHome}/mcp-gateway/gateway.yaml";

    xdg.configFile."mcp-gateway/gateway.yaml".source =
      if useSops
      then config.lib.file.mkOutOfStoreSymlink config.sops.templates."mcp-gateway.yaml".path
      else gatewayConfigFile;

    systemd.user.services.mcp-gateway = {
      Unit =
        {
          Description = "Universal MCP Gateway (Meta-MCP Multiplexer)";
          After =
            ["network.target"]
            ++ lib.optional useSops "sops-nix.service";
          Wants = lib.optional useSops "sops-nix.service";
          X-Restart-Triggers = ["${gatewayConfigFile}"];
        };
      Service = {
        ExecStart = "${lib.getExe cfg.package} serve --config ${activeGatewayConfigPath}";
        Environment = ["PATH=${config.home.profileDirectory}/bin:/run/current-system/sw/bin"];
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
