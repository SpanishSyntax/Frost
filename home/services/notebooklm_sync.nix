{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.frost.home.services.notebooklm_sync;
  jsonFormat = pkgs.formats.json {};
  envIgnores = config.frost.home.environment.ignores;

  notebookSubmodule = lib.types.submodule {
    options = {
      notebookId = lib.mkOption {
        type = lib.types.str;
        description = "Target Google NotebookLM notebook UUID.";
      };

      paths = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        description = "Local files or directories whose matching documents are synced to this notebook.";
      };

      extensions = lib.mkOption {
        type = lib.types.nullOr (lib.types.listOf lib.types.str);
        default = null;
        description = "Optional per-notebook extension allowlist overriding `extensions` (without leading dots).";
      };

      recursive = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Whether to descend recursively into configured directories.";
      };

      replaceMatchingTitle = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = ''
          When uploading a local file whose title matches an existing remote source in the notebook
          (for example, a legacy Google Drive reference), delete the superseded NotebookLM reference
          after the fresh local upload succeeds. Never touches files in Google Drive itself.
        '';
      };

      pruneRemoved = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = "Whether deleting a previously synced local file also removes its source from NotebookLM.";
      };
    };
  };

  syncConfig = {
    nlm_command = cfg.nlmCommand;
    profile = cfg.profile;
    state_file = cfg.stateFile;
    extensions = cfg.extensions;
    wait_for_processing = cfg.waitForProcessing;
    exclude_dirs = envIgnores.directories ++ cfg.excludeDirs;
    exclude_patterns = envIgnores.files ++ cfg.excludePatterns;
    notebooks = lib.mapAttrs (_: nb: {
      notebook_id = nb.notebookId;
      paths = nb.paths;
      extensions = nb.extensions;
      recursive = nb.recursive;
      replace_matching_title = nb.replaceMatchingTitle;
      prune_removed = nb.pruneRemoved;
    }) cfg.notebooks;
  };

  syncConfigFile = jsonFormat.generate "notebooklm-sync-config.json" syncConfig;

  nlmSyncScript = pkgs.writers.writePython3Bin "nlm-sync" {
    flakeIgnore = ["E501" "W503"];
  } ''
    import argparse
    import datetime
    import fnmatch
    import hashlib
    import json
    import os
    import shutil
    import subprocess
    import sys
    from pathlib import Path

    DEFAULT_CONFIG = "${syncConfigFile}"


    def sha256_file(path: Path) -> str:
        digest = hashlib.sha256()
        with path.open("rb") as fh:
            for chunk in iter(lambda: fh.read(1024 * 1024), b""):
                digest.update(chunk)
        return digest.hexdigest()


    def notify(summary: str, body: str) -> None:
        notify_bin = shutil.which("notify-send")
        if not notify_bin:
            return
        try:
            subprocess.run(
                [notify_bin, "-a", "nlm-sync", summary, body],
                check=False,
                stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL,
            )
        except OSError:
            pass


    def run_nlm(nlm_cmd: str, profile: str | None, args: list[str]) -> tuple[int, str, str]:
        cmd = [nlm_cmd] + args
        if profile:
            cmd += ["--profile", profile]
        proc = subprocess.run(cmd, capture_output=True, text=True, check=False)
        return proc.returncode, proc.stdout, proc.stderr


    def parse_json_output(raw: str) -> object:
        text = raw.strip()
        if not text:
            return None
        try:
            return json.loads(text)
        except json.JSONDecodeError:
            # Handle occasional leading log/warning lines before JSON payload
            for idx, ch in enumerate(text):
                if ch in "{[":
                    try:
                        return json.loads(text[idx:])
                    except json.JSONDecodeError:
                        continue
            raise


    def is_auth_error(output: str) -> bool:
        lowered = output.lower()
        markers = [
            "not logged in",
            "nlm login",
            "authentication",
            "cookies expired",
            "expired cookie",
            "unauthenticated",
            "credential store",
            "invalid credentials",
            "login required",
        ]
        return any(m in lowered for m in markers)


    def load_state(state_path: Path) -> dict:
        if not state_path.exists():
            return {"version": 1, "notebooks": {}}
        try:
            data = json.loads(state_path.read_text(encoding="utf-8"))
            if isinstance(data, dict) and isinstance(data.get("notebooks"), dict):
                return data
        except (OSError, json.JSONDecodeError):
            pass
        return {"version": 1, "notebooks": {}}


    def save_state(state_path: Path, state: dict) -> None:
        state_path.parent.mkdir(parents=True, exist_ok=True)
        tmp = state_path.with_suffix(".json.tmp")
        tmp.write_text(json.dumps(state, indent=2, sort_keys=True) + "\n", encoding="utf-8")
        tmp.replace(state_path)


    def is_excluded(path: Path, exclude_dirs: set[str], exclude_patterns: list[str]) -> bool:
        name = path.name
        if any(fnmatch.fnmatch(name, pat) for pat in exclude_patterns):
            return True
        if any(part in exclude_dirs for part in path.parts):
            return True
        return False


    def discover_files(
        paths: list[str],
        extensions: list[str],
        recursive: bool,
        exclude_dirs: set[str],
        exclude_patterns: list[str],
    ) -> list[Path]:
        allowed = {ext.lower().lstrip(".") for ext in extensions}
        found: dict[Path, None] = {}
        for raw in paths:
            p = Path(os.path.expanduser(raw))
            if not p.exists():
                print(f"  [warn] path does not exist: {p}", file=sys.stderr)
                continue
            if p.is_file():
                if not is_excluded(p, exclude_dirs, exclude_patterns):
                    ext = p.suffix.lower().lstrip(".")
                    if not allowed or ext in allowed:
                        found[p.resolve()] = None
                continue
            iterator = p.rglob("*") if recursive else p.glob("*")
            for candidate in iterator:
                if not candidate.is_file():
                    continue
                if is_excluded(candidate, exclude_dirs, exclude_patterns):
                    continue
                ext = candidate.suffix.lower().lstrip(".")
                if allowed and ext not in allowed:
                    continue
                found[candidate.resolve()] = None
        return sorted(found.keys())


    def fetch_remote_sources(nlm_cmd: str, profile: str | None, notebook_id: str, drive_only: bool = False) -> list[dict]:
        args = ["source", "list", notebook_id, "--json"]
        if drive_only:
            args = ["source", "list", notebook_id, "--drive", "--skip-freshness", "--json"]
        code, out, err = run_nlm(nlm_cmd, profile, args)
        if code != 0:
            combined = f"{out}\n{err}".strip()
            if is_auth_error(combined):
                notify("NotebookLM sync auth required", "Session expired. Run 'nlm login' in a terminal.")
                raise PermissionError(f"NotebookLM authentication failed; run 'nlm login'.\n{combined}")
            raise RuntimeError(f"nlm source list failed (exit {code}): {combined}")
        parsed = parse_json_output(out)
        if isinstance(parsed, list):
            return parsed
        if isinstance(parsed, dict):
            for key in ("sources", "drive_sources", "items"):
                if isinstance(parsed.get(key), list):
                    return parsed[key]
        return []


    def delete_sources(nlm_cmd: str, profile: str | None, source_ids: list[str], dry_run: bool) -> bool:
        ids = [sid for sid in dict.fromkeys(source_ids) if sid]
        if not ids:
            return True
        if dry_run:
            print(f"  [dry-run] would remove NotebookLM reference(s): {', '.join(ids)}")
            return True
        code, out, err = run_nlm(nlm_cmd, profile, ["source", "delete"] + ids + ["--confirm", "--json"])
        if code != 0:
            print(f"  [warn] failed to delete source(s) {ids}: {err.strip() or out.strip()}", file=sys.stderr)
            return False
        return True


    def add_local_file(
        nlm_cmd: str,
        profile: str | None,
        notebook_id: str,
        file_path: Path,
        title: str,
        wait_for_processing: bool,
    ) -> str:
        args = ["source", "add", notebook_id, "--file", str(file_path), "--title", title, "--json"]
        if wait_for_processing:
            args.append("--wait")
        code, out, err = run_nlm(nlm_cmd, profile, args)
        if code != 0:
            combined = f"{out}\n{err}".strip()
            if is_auth_error(combined):
                notify("NotebookLM sync auth required", "Session expired. Run 'nlm login' in a terminal.")
                raise PermissionError(f"NotebookLM authentication failed; run 'nlm login'.\n{combined}")
            raise RuntimeError(f"nlm source add failed for {file_path.name} (exit {code}): {combined}")
        parsed = parse_json_output(out)
        if isinstance(parsed, dict):
            sid = parsed.get("source_id") or parsed.get("id")
            if isinstance(sid, str) and sid:
                return sid
        raise RuntimeError(f"Unexpected JSON from nlm source add for {file_path.name}: {out.strip()}")


    def sync_notebook(
        name: str,
        nb_cfg: dict,
        global_cfg: dict,
        state: dict,
        state_path: Path,
        dry_run: bool,
        drop_drive: bool,
    ) -> dict[str, int]:
        nlm_cmd = global_cfg["nlm_command"]
        profile = global_cfg.get("profile")
        notebook_id = nb_cfg["notebook_id"]
        extensions = nb_cfg.get("extensions") or global_cfg["extensions"]
        recursive = nb_cfg.get("recursive", True)
        replace_matching = nb_cfg.get("replace_matching_title", True)
        prune_removed = nb_cfg.get("prune_removed", False)
        wait_for_processing = global_cfg.get("wait_for_processing", True)
        exclude_dirs = set(global_cfg.get("exclude_dirs", []))
        exclude_patterns = list(global_cfg.get("exclude_patterns", []))

        counts = {"uploaded": 0, "updated": 0, "skipped": 0, "pruned": 0, "dropped_drive": 0, "errors": 0}
        print(f"==> [{name}] notebook={notebook_id}")

        remote_sources = fetch_remote_sources(nlm_cmd, profile, notebook_id, drive_only=False)
        remote_by_id = {s["id"]: s for s in remote_sources if isinstance(s, dict) and s.get("id")}
        remote_ids_by_title: dict[str, list[str]] = {}
        for s in remote_sources:
            if isinstance(s, dict) and s.get("id") and s.get("title"):
                remote_ids_by_title.setdefault(s["title"], []).append(s["id"])

        nb_state = state["notebooks"].setdefault(name, {})
        local_files = discover_files(nb_cfg["paths"], extensions, recursive, exclude_dirs, exclude_patterns)
        seen_keys: set[str] = set()
        deleted_ids: set[str] = set()

        for file_path in local_files:
            key = str(file_path)
            seen_keys.add(key)
            title = file_path.name
            digest = sha256_file(file_path)
            prev = nb_state.get(key)

            if prev and prev.get("sha256") == digest and prev.get("source_id") in remote_by_id:
                counts["skipped"] += 1
                continue

            superseded_ids: list[str] = []
            if prev and prev.get("source_id") in remote_by_id:
                superseded_ids.append(prev["source_id"])
            if replace_matching:
                for match_id in remote_ids_by_title.get(title, []):
                    if match_id not in superseded_ids:
                        superseded_ids.append(match_id)

            action = "update" if superseded_ids else "upload"
            if dry_run:
                extra = f" (replacing {', '.join(superseded_ids)})" if superseded_ids else ""
                print(f"  [dry-run] {action}: {title} <- {file_path}{extra}")
                deleted_ids.update(superseded_ids)
                counts["updated" if superseded_ids else "uploaded"] += 1
                continue

            try:
                print(f"  [{action}] {title} <- {file_path}")
                new_id = add_local_file(nlm_cmd, profile, notebook_id, file_path, title, wait_for_processing)
                to_delete = [sid for sid in superseded_ids if sid != new_id]
                if to_delete:
                    delete_sources(nlm_cmd, profile, to_delete, dry_run=False)
                    deleted_ids.update(to_delete)
                    for sid in to_delete:
                        remote_by_id.pop(sid, None)
                remote_by_id[new_id] = {"id": new_id, "title": title}
                remote_ids_by_title[title] = [new_id]
                nb_state[key] = {
                    "sha256": digest,
                    "source_id": new_id,
                    "title": title,
                    "updated_at": datetime.datetime.now(datetime.timezone.utc).isoformat(),
                }
                save_state(state_path, state)
                counts["updated" if superseded_ids else "uploaded"] += 1
            except PermissionError:
                raise
            except Exception as exc:
                print(f"  [error] {title}: {exc}", file=sys.stderr)
                counts["errors"] += 1

        if prune_removed:
            for tracked_path in list(nb_state.keys()):
                if tracked_path not in seen_keys:
                    prev = nb_state[tracked_path]
                    sid = prev.get("source_id")
                    if sid and sid in remote_by_id:
                        print(f"  [prune] {prev.get('title', tracked_path)} ({sid})")
                        if delete_sources(nlm_cmd, profile, [sid], dry_run=dry_run):
                            deleted_ids.add(sid)
                            counts["pruned"] += 1
                    if not dry_run:
                        nb_state.pop(tracked_path, None)
                        save_state(state_path, state)

        if drop_drive:
            drive_sources = fetch_remote_sources(nlm_cmd, profile, notebook_id, drive_only=True)
            tracked_ids = {entry.get("source_id") for entry in nb_state.values()}
            drop_ids = [
                s["id"]
                for s in drive_sources
                if s.get("id") and s["id"] not in tracked_ids and s["id"] not in deleted_ids
            ]
            if drop_ids:
                print(f"  [drop-drive] removing {len(drop_ids)} legacy Google Drive reference(s) from NotebookLM")
                if delete_sources(nlm_cmd, profile, drop_ids, dry_run=dry_run):
                    counts["dropped_drive"] += len(drop_ids)

        print(
            f"  summary: uploaded={counts['uploaded']} updated={counts['updated']} "
            f"skipped={counts['skipped']} pruned={counts['pruned']} "
            f"dropped_drive={counts['dropped_drive']} errors={counts['errors']}"
        )
        return counts


    def main() -> int:
        parser = argparse.ArgumentParser(
            prog="nlm-sync",
            description="Hash-tracked sync of local files/folders to Google NotebookLM notebooks.",
        )
        parser.add_argument("-c", "--config", default=DEFAULT_CONFIG, help="Path to JSON sync config.")
        parser.add_argument("-n", "--notebook", action="append", help="Sync only named notebook(s) from config.")
        parser.add_argument("--dry-run", action="store_true", help="Show planned uploads/replacements without modifying NotebookLM.")
        parser.add_argument(
            "--drop-drive",
            action="store_true",
            help="Also remove any remaining legacy Google Drive references from synced notebooks (never deletes files from Drive).",
        )
        args = parser.parse_args()

        config_path = Path(os.path.expanduser(args.config))
        if not config_path.exists():
            print(f"Error: config file not found: {config_path}", file=sys.stderr)
            return 1

        global_cfg = json.loads(config_path.read_text(encoding="utf-8"))
        notebooks = global_cfg.get("notebooks", {})
        if not notebooks:
            print("No notebooks configured; nothing to sync.")
            return 0

        selected = args.notebook if args.notebook else list(notebooks.keys())
        unknown = [n for n in selected if n not in notebooks]
        if unknown:
            print(f"Error: unknown notebook(s): {', '.join(unknown)}. Configured: {', '.join(notebooks.keys())}", file=sys.stderr)
            return 1

        state_path = Path(os.path.expanduser(global_cfg["state_file"]))
        state = load_state(state_path)

        total_errors = 0
        try:
            for name in selected:
                counts = sync_notebook(
                    name=name,
                    nb_cfg=notebooks[name],
                    global_cfg=global_cfg,
                    state=state,
                    state_path=state_path,
                    dry_run=args.dry_run,
                    drop_drive=args.drop_drive,
                )
                total_errors += counts["errors"]
        except PermissionError as exc:
            print(f"Error: {exc}", file=sys.stderr)
            return 2

        return 1 if total_errors > 0 else 0


    if __name__ == "__main__":
        sys.exit(main())
  '';
in {
  options.frost.home.services.notebooklm_sync = {
    enable = lib.mkEnableOption "Declarative local-folder to Google NotebookLM source sync service";

    nlmCommand = lib.mkOption {
      type = lib.types.str;
      default = "nlm";
      description = "Executable name or path for the `nlm` CLI (provided when `frost.home.apps.ai.infra.mcp.servers.notebooklm.enable = true`).";
    };

    profile = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      description = "Optional `nlm` authentication profile name.";
    };

    stateFile = lib.mkOption {
      type = lib.types.str;
      default = "${config.xdg.stateHome}/notebooklm-sync/state.json";
      description = "Path to the local SHA-256 sync state manifest.";
    };

    extensions = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = ["pdf" "md" "txt"];
      description = "Default file extensions (without leading dot) eligible for NotebookLM upload.";
    };

    excludeDirs = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [".stversions" ".stfolder"];
      description = "Additional directory names to skip (merged with `frost.home.environment.ignores.directories`).";
    };

    excludePatterns = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [
        "*.sync-conflict-*"
        ".syncthing.*"
        "*.tmp"
        ".DS_Store"
      ];
      description = "Additional filename glob patterns to skip (merged with `frost.home.environment.ignores.files`).";
    };

    waitForProcessing = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Wait for NotebookLM to finish indexing each uploaded source before deleting the superseded reference.";
    };

    timer = {
      enable = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Whether to run `nlm-sync` periodically via a systemd user timer.";
      };

      interval = lib.mkOption {
        type = lib.types.str;
        default = "30m";
        description = "Systemd timer `OnUnitActiveSec` interval between automatic sync passes.";
      };

      onBootSec = lib.mkOption {
        type = lib.types.str;
        default = "5m";
        description = "Delay after session boot before the first automatic sync pass.";
      };
    };

    notebooks = lib.mkOption {
      type = lib.types.attrsOf notebookSubmodule;
      default = {};
      description = "Named NotebookLM sync targets mapping local paths to NotebookLM notebook IDs.";
    };
  };

  config = lib.mkIf cfg.enable {
    home.packages = [nlmSyncScript];

    systemd.user.services.notebooklm-sync = {
      Unit = {
        Description = "Sync local documents to Google NotebookLM notebooks";
        After = ["network-online.target"];
        Wants = ["network-online.target"];
      };

      Service = {
        Type = "oneshot";
        ExecStart = "${lib.getExe nlmSyncScript}";
        Environment = [
          "PATH=${config.home.profileDirectory}/bin:/run/current-system/sw/bin"
        ];
      };
    };

    systemd.user.timers.notebooklm-sync = lib.mkIf cfg.timer.enable {
      Unit = {
        Description = "Periodic Google NotebookLM local source sync";
      };

      Timer = {
        OnBootSec = cfg.timer.onBootSec;
        OnUnitActiveSec = cfg.timer.interval;
        Persistent = true;
      };

      Install = {
        WantedBy = ["timers.target"];
      };
    };
  };
}
