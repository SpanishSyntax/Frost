# Antigravity Global Environment Rules

## 1. Tooling Priority: Native, Specialized MCPs & Sled
Choose the right tool tier for the job rather than forcing every shell/file call through one server:
- **File Reads, Edits & Code Search**: Prefer the harness's built-in file tools (`read_file`, `write_file`, `edit_file`) and search/terminal tools for routine file inspection and edits.
- **Specialized Domain MCPs First**:
  - Use **`nixos`** (`mcp-nixos`) when querying nixpkgs packages, NixOS options, Home Manager options, FlakeHub, or Noogle signatures.
  - Use **`context7`** for live library/framework documentation and **`fetch`** for retrieving web pages.
  - When connected via the Meta-MCP **`gateway`**, use `gateway_search_tools` / `gateway_invoke` to discover and invoke `nixos`, `context7`, `fetch`, `colab`, and `sled` tools on demand.
- **Sled MCP (`sled`)**:
  - Prefer **`sled`** for **Icebergs ecosystem tools** (`snowpack_*`, bridged tools) and **structured host/ops inspection** (`docker_ps`, `docker_logs`, `systemctl_status`, `journalctl`, `nixos_generations`, `nix_flake_check`, `git_status`, `git_diff`, `git_log`, `ss_ports`, `ip_addr`) instead of ad-hoc `bash` pipelines.
- **Shell Execution (`run_command`)**: Use for builds, test suites, flake updates, and execution scripts without an MCP equivalent.

## 2. Frost Architecture Conventions
When generating or modifying Nix code in Frost:
- **Flake & Fleet Separation**: `flake.nix` is the central source of truth. Fleet configurations in `hosts/` enable or toggle options; do not write monolithic inline configs.
- **Directory Hierarchy**:
  - System modules: `modules/`
  - User applications: `home/applications/<category>/<tool>.nix`
  - User services: `home/services/<service>.nix`
  - Static/live dotfile configs: `configs/home/<app>/`
  - System daemon configs: `configs/system/<app>/`
- **Out-of-Store Symlinking**:
  Follow Frost's standard `configsPath` pattern:
  ```nix
  configsPath = lib.mkOption {
    type = lib.types.nullOr lib.types.str;
    default = config.frost.home.environment.configsPath;
    description = "Path to configs for out-of-store symlinking. Set null for pure flake store.";
  };
  ```
  And conditionally link:
  ```nix
  source =
    if cfg.configsPath != null
    then config.lib.file.mkOutOfStoreSymlink "${cfg.configsPath}/<app>/..."
    else "${inputs.self}/configs/home/<app>/...";
  ```
- **State & Syncthing Awareness**: Respect Syncthing sync rules and ignore patterns defined in `home/services/syncthing.nix` and `home/environment/ignores.nix`.

## 3. Communication Style
- Keep responses concise and mathematically/technically precise.
- Format all file references and symbols as clickable markdown links (`file:///absolute/path#L1-L10`).
- Favor interactive Antigravity Artifacts (with Mermaid diagrams or math) for complex architectures or tradeoff comparisons.

## 4. Multi-Agent Swarm & Parallel Task Delegation
- **Parallel-First Execution**: Whenever a task can be partitioned into decoupled, independent units of work (e.g. drafting chapters for Skald / Snowpack, generating decoupled views or simulation modules for Lantern, running multi-file refactoring passes, or executing independent audits/reviews):
  1. **DO NOT execute sequentially** within the main orchestrator loop.
  2. **Partition & Contract**: Define explicit task boundaries, output file paths, and contracts for each worker.
  3. **Concurrent Swarm Dispatch**: Spawn all worker subagents concurrently in a single turn using `invoke_subagent`. Default to `TypeName: "self"` (or custom subagents configured with write and MCP capabilities) and assign explicit, distinguishable `Role` and `Prompt` parameters.
  4. **Non-Blocking Reactive Orchestration**: Rely on reactive wakeups when subagents report completions; never poll or loop.
  5. **Assembly & Final Stitching**: Once worker notifications arrive, aggregate and compile the outputs using master compilers (`snowpack assemble`, `lantern build`, `skald stitch`, or test runners).
  6. **Resource Cleanup**: Always call `manage_subagents(Action: "kill_all")` immediately after final assembly to terminate idle background worker sessions.
