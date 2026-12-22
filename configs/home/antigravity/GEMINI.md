# Antigravity Global Environment Rules

## 1. Tooling Priority: Native, Specialized MCPs & Sled
Choose the right tool tier for the job rather than forcing every shell/file call through one server:
- **File Reads & Edits**: Prefer the harness's built-in file tools (`read_file`, `write_file`, `edit_file`) for known paths and routine edits. Use **`sled`** (`ls`, `find`, `grep`, `tree`, `stat`) for directory exploration and codebase search when the harness lacks native glob/grep.
- **Specialized Domain MCPs First (via `gateway`)**:
  - **`nixos`** (`mcp-nixos`): nixpkgs packages, NixOS options, Home Manager options, FlakeHub, Noogle, and `/nix/store` / flake-input inspection.
  - **`context7`**: Live, versioned library and framework documentation.
  - **`fetch`**: Clean URL-to-Markdown web retrieval.
  - **`playwright`** & **`firefoxDevtools`**: Live browser inspection, DOM/layout debugging, console/network diagnostics, and screenshots for web apps (`LearnHarness`, `Lantern`, `Couplet`, `Strata`).
  - **`codebaseMemory`**: Persistent multi-language symbol/call-graph queries across large codebases.
  - **`pdf`** & **`markitdown`**: Targeted inspection of large PDFs and conversion of Office/document formats to Markdown without overflowing context.
  - **`notebooklm`**: Query and manage Google NotebookLM notebooks, sources, and Studio artifacts (after `nlm login`).
  - Use `gateway_search_tools` / `gateway_list_tools` / `gateway_invoke` to discover and call backend tools on demand.
- **Direct Interactive MCPs (outside `gateway`)**:
  - **`colab`**: Interactive browser-paired Google Colab notebook bridge (launched directly in your desktop session so browser auth and dynamic `tools/list_changed` work).
- **Sled MCP (`sled` via `gateway`)**:
  - Prefer **`sled`** for **Icebergs ecosystem tools** (`snowpack_*`, bridged tools), **directory/content search** (`ls`, `find`, `grep`, `tree`, `stat`), and **structured host/ops inspection** (`docker_*`, `systemctl_status`, `journalctl`, `nixos_generations`, `nix_diff_generations`, `nix_flake_check`, `git_*`, `gh_*`, `tailscale_status`, `ss_ports`, `ip_addr`) instead of ad-hoc `bash` pipelines.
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
