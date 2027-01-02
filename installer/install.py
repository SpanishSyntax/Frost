"""Frost OS Declarative Installer — Prism-powered Terminal UI."""

from __future__ import annotations

import argparse
import json
import math
import os
import re
import shutil
import stat
import subprocess
import sys
import tempfile
from dataclasses import dataclass
from pathlib import Path

from prism import UI

DEFAULT_FLAKE_URI = "github:SpanishSyntax/Frost"

STARTER_HOSTS: dict[str, dict[str, str]] = {
    "workstation": {
        "disk": "/dev/nvme0n1",
        "swap": "8G",
        "user": "wanderer",
        "hostname": "frost-workstation",
        "keymap": "us",
        "desc": "Hyprland + Caelestia + Airlock (default user: wanderer)",
        "layout": "Disko (LUKS2 + Btrfs)",
    },
    "server": {
        "disk": "/dev/sda",
        "swap": "",
        "user": "frost",
        "hostname": "frost-server",
        "keymap": "us",
        "desc": "Headless Docker + OpenSSH (default user: frost)",
        "layout": "Disko (Btrfs)",
    },
}

KEYMAP_PRESETS: list[tuple[str, str, str]] = [
    ("us", "us", "US English (QWERTY)"),
    ("es", "es", "Spanish (Spain)"),
    ("latam", "latam", "Spanish (Latin America)"),
    ("gb", "gb", "UK English"),
    ("de", "de", "German (QWERTZ)"),
    ("fr", "fr", "French (AZERTY)"),
    ("pt", "pt", "Portuguese"),
    ("br", "br", "Portuguese (Brazil ABNT2)"),
    ("it", "it", "Italian"),
]

# Mapping from XKB layouts to Linux console keymaps where they differ
CONSOLE_KEYMAP_MAP: dict[str, str] = {
    "gb": "uk",
    "latam": "la-latin1",
    "br": "br-abnt2",
    "de": "de-latin1",
    "fr": "fr",
    "pt": "pt-latin1",
}

EXTRA_SUBSTITUTERS = (
    "https://glacier.cachix.org "
    "https://nix-community.cachix.org "
    "https://tapes.cachix.org "
    "https://cache.flox.dev"
)

EXTRA_TRUSTED_PUBLIC_KEYS = (
    "glacier.cachix.org-1:FsFpCwnVLYKA5n4ZFGMRkO/HNkM4I8dlOLetUlFoVfI= "
    "nix-community.cachix.org-1:mB9FSh9qf2dCimDSUo8Zy7bkq5CX+/rkCWyvRCYg3Fs= "
    "tapes.cachix.org-1:7kG+f53cmbxxASjiOPF9il5CQbNOVtgm676ld0lwP7U= "
    "flox-cache-public-1:7F4OyH7ZCnFhcze3fJdfyXYLQw/aV7GEed86nQ7IsOs="
)

NIX_CONFIG_BLOCK = (
    "experimental-features = nix-command flakes\n"
    f"extra-substituters = {EXTRA_SUBSTITUTERS}\n"
    f"extra-trusted-public-keys = {EXTRA_TRUSTED_PUBLIC_KEYS}\n"
)

ui = UI(app_name="frost", icon="❄️", badge_color="1;36")


@dataclass
class InstallPlan:
    host: str
    flake_uri: str
    target_disk: str
    swap_size: str
    username: str
    hostname: str
    keymap: str
    nvidia_mode: str  # "", "open", "proprietary", "skip"


def configure_nix_env() -> None:
    """Inject flakes and Frost binary caches into NIX_CONFIG for child processes."""
    existing = os.environ.get("NIX_CONFIG", "")
    os.environ["NIX_CONFIG"] = f"{NIX_CONFIG_BLOCK}\n{existing}".strip()


def detect_default_flake() -> str:
    """Use local directory when inside a flake checkout, else upstream Frost."""
    if Path("flake.nix").is_file():
        return "."
    return DEFAULT_FLAKE_URI


def is_block_device(path: str) -> bool:
    """Return True if path exists and is a block device."""
    try:
        return stat.S_ISBLK(os.stat(path).st_mode)
    except OSError:
        return False


def list_block_devices() -> list[dict[str, str]]:
    """Query physical/virtual whole disks via lsblk JSON output."""
    try:
        proc = subprocess.run(
            ["lsblk", "-J", "-d", "-p", "-e", "7,11,1,252", "-o", "NAME,SIZE,MODEL,TRAN"],
            capture_output=True,
            text=True,
            check=True,
        )
        data = json.loads(proc.stdout)
        devices: list[dict[str, str]] = []
        for dev in data.get("blockdevices", []):
            name = (dev.get("name") or "").strip()
            if not name:
                continue
            devices.append(
                {
                    "name": name,
                    "size": (dev.get("size") or "?").strip(),
                    "model": (dev.get("model") or "Unknown model").strip(),
                    "tran": (dev.get("tran") or "").strip().upper(),
                }
            )
        return devices
    except (subprocess.SubprocessError, json.JSONDecodeError, OSError):
        return []


def detect_ram_gib() -> int | None:
    """Detect total physical RAM in GiB (rounded up to match installed DIMM size)."""
    try:
        meminfo = Path("/proc/meminfo").read_text(encoding="utf-8")
        match = re.search(r"^MemTotal:\s+(\d+)\s+kB", meminfo, re.MULTILINE)
        if not match:
            return None
        kb = int(match.group(1))
        return max(1, math.ceil(kb / (1024 * 1024)))
    except (OSError, ValueError):
        return None


def detect_nvidia_gpu() -> bool:
    """Return True if a discrete NVIDIA VGA/3D PCI GPU (vendor 0x10de) is present."""
    pci_dir = Path("/sys/bus/pci/devices")
    if not pci_dir.is_dir():
        return False
    for dev in pci_dir.iterdir():
        try:
            vendor = (dev / "vendor").read_text(encoding="utf-8").strip().lower()
            pci_class = (dev / "class").read_text(encoding="utf-8").strip().lower()
        except OSError:
            continue
        if vendor == "0x10de" and pci_class.startswith(("0x0300", "0x0302")):
            return True
    return False


def is_valid_swap_size(value: str) -> bool:
    """Return True for valid Disko swapfile sizes like 4G, 16G, 512M."""
    return bool(re.fullmatch(r"[1-9]\d*[MG]", value))


def is_valid_username(value: str) -> bool:
    """Return True for valid POSIX usernames (excluding reserved root)."""
    return bool(re.fullmatch(r"[a-z_][a-z0-9_-]{0,31}", value)) and value != "root"


def is_valid_hostname(value: str) -> bool:
    """Return True for valid RFC-1123 hostnames."""
    return bool(re.fullmatch(r"[a-zA-Z0-9][a-zA-Z0-9-]{0,62}", value))


def select_host_and_flake(
    arg_host: str | None, arg_flake: str | None
) -> tuple[str, str]:
    """Resolve host profile and flake URI, prompting interactively when omitted."""
    flake_uri = arg_flake or detect_default_flake()

    if arg_host:
        return arg_host, flake_uri

    choice = ui.select(
        "Select target host profile",
        [
            ("workstation", "workstation", STARTER_HOSTS["workstation"]["desc"]),
            ("server", "server", STARTER_HOSTS["server"]["desc"]),
            (
                "__custom__",
                "Custom host...",
                "Specify a host name & flake URI (e.g. private Glacier fleet)",
            ),
        ],
    )

    if choice == "__custom__":
        host = ""
        while not host:
            host = ui.prompt("Host configuration name (e.g. Framework)").strip()
        if not arg_flake:
            flake_uri = ui.prompt("Flake URI", default=flake_uri).strip() or flake_uri
        return host, flake_uri

    return choice, flake_uri


def select_target_disk(host: str, arg_disk: str | None) -> str:
    """Resolve target disk via CLI flag or interactive Prism menu."""
    default_disk = STARTER_HOSTS.get(host, {}).get("disk", "")

    if arg_disk:
        if not is_block_device(arg_disk):
            ui.error_panel(
                "Invalid Block Device",
                [f"'{arg_disk}' does not exist or is not a block device."],
            )
            sys.exit(1)
        return arg_disk

    devices = list_block_devices()
    if default_disk and not is_block_device(default_disk):
        ui.warn(
            f"Default disk '{default_disk}' for '{host}' was not detected on this machine."
        )

    if devices:
        options: list[tuple[str, str, str]] = []
        default_idx = 0
        for idx, dev in enumerate(devices):
            parts = [dev["size"]]
            if dev["tran"]:
                parts.append(dev["tran"])
            parts.append(dev["model"])
            if dev["name"] == default_disk:
                parts.append("(default)")
                default_idx = idx
            options.append((dev["name"], dev["name"], " · ".join(parts)))

        if not default_disk:
            options.insert(
                0,
                (
                    "__flake_default__",
                    "Use flake default",
                    "Keep the device declared in the host's disko.nix",
                ),
            )
            default_idx = 0

        options.append(
            (
                "__manual__",
                "Enter device path manually...",
                "Type a custom /dev/... block device path",
            )
        )

        selected = ui.select("Select target installation disk", options, default_index=default_idx)
        if selected == "__flake_default__":
            return ""
        if selected != "__manual__":
            return selected

    while True:
        disk = ui.prompt(
            "Target block device (e.g. /dev/nvme0n1 or /dev/sda)",
            default=default_disk if (default_disk and is_block_device(default_disk)) else "",
        ).strip()
        if not disk and not default_disk:
            return ""
        if is_block_device(disk):
            return disk
        ui.error(f"'{disk}' is not a valid block device. Please try again.")


def select_swap_size(host: str, arg_swap: str | None) -> str:
    """Resolve Btrfs swapfile size via CLI flag or RAM-aware Prism menu."""
    default_swap = STARTER_HOSTS.get(host, {}).get("swap", "")

    if arg_swap:
        normalized = arg_swap.strip().upper()
        if not is_valid_swap_size(normalized):
            ui.error_panel(
                "Invalid Swap Size",
                [f"'{arg_swap}' is not a valid swapfile size (use e.g. 4G, 8G, 16G, 512M)."],
            )
            sys.exit(1)
        return normalized

    if not default_swap:
        return ""

    ram_gib = detect_ram_gib()
    options: list[tuple[str, str, str]] = []
    seen: set[str] = set()

    if ram_gib is not None:
        ram_opt = f"{ram_gib}G"
        options.append(
            (
                ram_opt,
                ram_opt,
                f"Match detected {ram_gib} GiB RAM (hibernation-ready, recommended)",
            )
        )
        seen.add(ram_opt)

    presets = [
        ("4G", "Lightweight / small VM"),
        ("8G", "Standard desktop swap"),
        ("16G", "Workstation / multitasking"),
        ("32G", "Heavy workloads / 32 GiB hibernation"),
    ]
    for size, desc in presets:
        if size not in seen:
            options.append((size, size, desc))
            seen.add(size)

    options.append(
        (
            "__custom__",
            "Enter custom size...",
            "Type a custom swapfile size (e.g. 12G, 24G, 512M)",
        )
    )

    title = (
        f"Select swapfile size (detected {ram_gib} GiB RAM)"
        if ram_gib is not None
        else "Select swapfile size"
    )
    selected = ui.select(title, options, default_index=0)
    if selected != "__custom__":
        return selected

    fallback = f"{ram_gib}G" if ram_gib is not None else default_swap
    while True:
        entered = ui.prompt(
            "Swapfile size (e.g. 8G, 16G, 512M)", default=fallback
        ).strip().upper()
        if is_valid_swap_size(entered):
            return entered
        ui.error(f"'{entered}' is not valid. Use a number followed by M or G (e.g. 16G).")


def select_identity(
    host: str, arg_user: str | None, arg_hostname: str | None
) -> tuple[str, str]:
    """Resolve username and hostname for starter hosts (1-Enter defaults)."""
    meta = STARTER_HOSTS.get(host)
    if meta is None:
        return arg_user or "", arg_hostname or ""

    default_user = meta["user"]
    default_hostname = meta["hostname"]

    if arg_user:
        if not is_valid_username(arg_user):
            ui.error_panel(
                "Invalid Username",
                [f"'{arg_user}' must be lowercase POSIX ([a-z_][a-z0-9_-]*), not 'root'."],
            )
            sys.exit(1)
        username = arg_user
    else:
        while True:
            entered = ui.prompt("Username", default=default_user).strip()
            if is_valid_username(entered):
                username = entered
                break
            ui.error("Use lowercase letters, digits, '-' or '_' (not 'root').")

    if arg_hostname:
        if not is_valid_hostname(arg_hostname):
            ui.error_panel(
                "Invalid Hostname",
                [f"'{arg_hostname}' must contain only letters, digits, and '-'."],
            )
            sys.exit(1)
        hostname = arg_hostname
    else:
        while True:
            entered = ui.prompt("Hostname", default=default_hostname).strip()
            if is_valid_hostname(entered):
                hostname = entered
                break
            ui.error("Hostname may contain only letters, digits, and '-'.")

    return username, hostname


def select_keymap(host: str, arg_keymap: str | None) -> str:
    """Resolve keyboard layout for console (LUKS), Airlock, and Hyprland."""
    if host not in STARTER_HOSTS:
        return arg_keymap or ""

    if arg_keymap:
        return arg_keymap.strip()

    options = [
        *KEYMAP_PRESETS,
        ("__custom__", "Other layout...", "Enter an XKB layout code (e.g. pl, nl, se, jp)"),
    ]
    selected = ui.select("Select keyboard layout", options, default_index=0)
    if selected != "__custom__":
        return selected

    while True:
        entered = ui.prompt("XKB keyboard layout code", default="us").strip()
        if re.fullmatch(r"[a-zA-Z0-9_-]{1,24}", entered):
            return entered
        ui.error("Invalid layout code.")


def select_nvidia_mode(host: str, arg_nvidia: str | None) -> str:
    """Auto-detect NVIDIA GPU on graphical workstation and offer driver choice."""
    if host != "workstation":
        return ""

    if arg_nvidia:
        return arg_nvidia

    if not detect_nvidia_gpu():
        return ""

    ui.info("NVIDIA GPU detected on this machine.")
    return ui.select(
        "Select NVIDIA GPU driver",
        [
            ("open", "NVIDIA Open Kernel Module", "RTX 20/30/40/50 & GTX 16 series (recommended)"),
            ("proprietary", "NVIDIA Proprietary", "Older GTX 900/1000 series"),
            ("skip", "Skip (nouveau)", "Use open-source driver without NVIDIA module"),
        ],
        default_index=0,
    )


def apply_workstation_patches(tmp_flake: Path, plan: InstallPlan) -> None:
    """Patch starter workstation/server files inside the staged flake copy."""
    meta = STARTER_HOSTS.get(plan.host, {})
    default_disk = meta.get("disk", "")
    default_swap = meta.get("swap", "")
    default_user = meta.get("user", "")
    default_hostname = meta.get("hostname", "")
    default_keymap = meta.get("keymap", "us")

    host_dir = tmp_flake / "hosts" / plan.host
    if not host_dir.is_dir():
        host_dir = tmp_flake / "hosts" / plan.host.lower()

    # 1. Patch disko.nix (target disk & swapfile size)
    disko_file = host_dir / "disko.nix"
    if disko_file.is_file():
        patched = disko_file.read_text(encoding="utf-8")
        if plan.target_disk and plan.target_disk != default_disk:
            patched, count = re.subn(
                r'(device\s*=\s*(?:lib\.mkDefault\s+)?)"/dev/[^"]+"',
                rf'\1"{plan.target_disk}"',
                patched,
                count=1,
            )
            if count == 0 or plan.target_disk not in patched:
                raise RuntimeError(
                    f"Failed to patch target disk '{plan.target_disk}' into {disko_file}."
                )
        if plan.swap_size and plan.swap_size != default_swap:
            patched, count = re.subn(
                r'(swap\.swapfile\.size\s*=\s*)"[^"]+"',
                rf'\1"{plan.swap_size}"',
                patched,
                count=1,
            )
            if count == 0 or f'"{plan.swap_size}"' not in patched:
                raise RuntimeError(
                    f"Failed to patch swapfile size '{plan.swap_size}' into {disko_file}."
                )
        disko_file.write_text(patched, encoding="utf-8")
    elif (plan.target_disk and plan.target_disk != default_disk) or (
        plan.swap_size and plan.swap_size != default_swap
    ):
        raise RuntimeError(
            f"Could not locate hosts/{plan.host}/disko.nix in flake to apply overrides."
        )

    # 2. Patch configuration.nix (hostname, keymap, nh.flake, NVIDIA driver)
    cfg_file = host_dir / "configuration.nix"
    if cfg_file.is_file() and plan.host in STARTER_HOSTS:
        cfg_text = cfg_file.read_text(encoding="utf-8")

        if plan.hostname and plan.hostname != default_hostname:
            cfg_text = re.sub(
                r'(hostname\s*=\s*)"[^"]+"',
                rf'\1"{plan.hostname}"',
                cfg_text,
                count=1,
            )

        if plan.username and plan.username != default_user:
            cfg_text = cfg_text.replace(
                f'"/home/{default_user}/Frost"',
                f'"/home/{plan.username}/Frost"',
            )

        if plan.keymap and plan.keymap != default_keymap:
            console_km = CONSOLE_KEYMAP_MAP.get(plan.keymap, plan.keymap)
            cfg_text = re.sub(
                r'(boot\.console\.keymap\s*=\s*)"[^"]+"',
                rf'\1"{console_km}"',
                cfg_text,
                count=1,
            )
            cfg_text = re.sub(
                r'(services\.xserver\.xkb\.layout\s*=\s*)"[^"]+"',
                rf'\1"{plan.keymap}"',
                cfg_text,
                count=1,
            )

        if plan.nvidia_mode in ("open", "proprietary"):
            open_val = "true" if plan.nvidia_mode == "open" else "false"
            nvidia_block = (
                "\n  # NVIDIA GPU driver configured by frost-install\n"
                '  services.xserver.videoDrivers = ["nvidia"];\n'
                "  hardware.nvidia = {\n"
                "    modesetting.enable = true;\n"
                f"    open = {open_val};\n"
                "    nvidiaSettings = true;\n"
                "  };\n"
            )
            cfg_text = cfg_text.replace(
                "  hardware.graphics.enable = true;",
                f"  hardware.graphics.enable = true;{nvidia_block}",
                1,
            )

        cfg_file.write_text(cfg_text, encoding="utf-8")

    # 3. Patch username across users.nix, home-manager.nix, and starter user profile
    if plan.host in STARTER_HOSTS and plan.username and plan.username != default_user:
        users_file = host_dir / "users.nix"
        if users_file.is_file():
            txt = users_file.read_text(encoding="utf-8")
            txt = txt.replace(f"users.users.{default_user}", f"users.users.{plan.username}")
            txt = re.sub(
                r'(description\s*=\s*)"[^"]+"',
                rf'\1"{plan.username}"',
                txt,
                count=1,
            )
            users_file.write_text(txt, encoding="utf-8")

        hm_file = host_dir / "home-manager.nix"
        if hm_file.is_file():
            txt = hm_file.read_text(encoding="utf-8")
            txt = txt.replace(
                f"home-manager.users.{default_user}",
                f"home-manager.users.{plan.username}",
            )
            txt = txt.replace(
                f'home.username = "{default_user}"',
                f'home.username = "{plan.username}"',
            )
            txt = txt.replace(
                f'home.homeDirectory = "/home/{default_user}"',
                f'home.homeDirectory = "/home/{plan.username}"',
            )
            hm_file.write_text(txt, encoding="utf-8")

        user_profile = tmp_flake / "home" / "users" / f"{default_user}.nix"
        if user_profile.is_file():
            txt = user_profile.read_text(encoding="utf-8")
            txt = re.sub(
                r'(userName\s*=\s*)"[^"]+"',
                rf'\1"{plan.username}"',
                txt,
                count=1,
            )
            user_profile.write_text(txt, encoding="utf-8")

    # 3b. Ensure workstation Home Manager configsPath points at saved ~/Frost/configs/home
    # so ~/.config/caelestia/shell.json (and nvim/zsh.d) are writable out-of-store symlinks
    if plan.host == "workstation":
        effective_user = plan.username or default_user
        hm_file = host_dir / "home-manager.nix"
        if hm_file.is_file() and effective_user:
            txt = hm_file.read_text(encoding="utf-8")
            target_path = f'"/home/{effective_user}/Frost/configs/home"'
            if "frost.home.environment.configsPath" in txt:
                txt = re.sub(
                    r'(frost\.home\.environment\.configsPath\s*=\s*(?:lib\.mkDefault\s+)?)"[^"]+"',
                    rf"\1{target_path}",
                    txt,
                    count=1,
                )
            else:
                configs_line = (
                    f"      frost.home.environment.configsPath = lib.mkDefault {target_path};"
                )
                txt = txt.replace(
                    "      home.stateVersion = stateVersion;",
                    f"      home.stateVersion = stateVersion;\n{configs_line}",
                    1,
                )
            hm_file.write_text(txt, encoding="utf-8")

    # 4. Patch Hyprland Caelestia keyboard layout for workstation
    if plan.host == "workstation" and plan.keymap and plan.keymap != default_keymap:
        hypr_user = tmp_flake / "configs" / "home" / "caelestia" / "hypr-user.lua"
        if hypr_user.is_file():
            txt = hypr_user.read_text(encoding="utf-8")
            txt = re.sub(
                r'(kb_layout\s*=\s*)"[^"]+"',
                rf'\1"{plan.keymap}"',
                txt,
                count=1,
            )
            hypr_user.write_text(txt, encoding="utf-8")

    # 5. Alias custom/default hostname in staged flake.nix so bare `nh os switch` works on Day 1
    flake_nix = tmp_flake / "flake.nix"
    if (
        plan.host in STARTER_HOSTS
        and plan.hostname
        and plan.hostname != plan.host
        and flake_nix.is_file()
    ):
        txt = flake_nix.read_text(encoding="utf-8")
        anchor = f'{plan.host} = mkSystem {{host = "{plan.host}";}};'
        alias_line = f'"{plan.hostname}" = mkSystem {{host = "{plan.host}";}};'
        if anchor in txt and alias_line not in txt:
            txt = txt.replace(anchor, f"{anchor}\n      {alias_line}", 1)
            flake_nix.write_text(txt, encoding="utf-8")


def stage_flake(plan: InstallPlan, tmp_root: Path) -> Path:
    """Clone or copy flake into tmp_root and apply all upfront customizations."""
    tmp_flake = tmp_root / "flake"
    flake_path = Path(plan.flake_uri)

    if flake_path.is_dir() and (flake_path / "flake.nix").is_file():
        shutil.copytree(
            flake_path,
            tmp_flake,
            symlinks=True,
            ignore=shutil.ignore_patterns(".git"),
        )
    else:
        subprocess.run(
            [
                "nix",
                "--extra-experimental-features",
                "nix-command flakes",
                "flake",
                "clone",
                plan.flake_uri,
                "--dest",
                str(tmp_flake),
            ],
            check=True,
            capture_output=True,
            text=True,
        )
        git_dir = tmp_flake / ".git"
        if git_dir.exists():
            shutil.rmtree(git_dir)

    apply_workstation_patches(tmp_flake, plan)
    return tmp_flake


def cleanup_previous_mounts() -> None:
    """Clean up leftover mounts/swap/LUKS mapper from any earlier aborted install."""
    subprocess.run(["swapoff", "-a"], check=False, capture_output=True)
    subprocess.run(["umount", "-R", "/mnt"], check=False, capture_output=True)
    if Path("/dev/mapper/cryptroot").exists():
        subprocess.run(["cryptsetup", "close", "cryptroot"], check=False, capture_output=True)


def copy_live_wifi_connections() -> int:
    """Carry over NetworkManager Wi-Fi profiles from the live ISO into /mnt."""
    src_dir = Path("/etc/NetworkManager/system-connections")
    if not src_dir.is_dir():
        return 0
    files = [p for p in src_dir.iterdir() if p.is_file()]
    if not files:
        return 0
    dst_dir = Path("/mnt/etc/NetworkManager/system-connections")
    dst_dir.mkdir(parents=True, exist_ok=True)
    copied = 0
    for src in files:
        dst = dst_dir / src.name
        shutil.copy2(src, dst)
        os.chmod(dst, 0o600)
        copied += 1
    return copied


def save_installed_flake(staged_flake: Path, username: str) -> Path | None:
    """Persist the installed flake into /mnt/home/<user>/Frost for immediate rebuilds."""
    if not username:
        return None
    target = Path("/mnt/home") / username / "Frost"
    target.parent.mkdir(parents=True, exist_ok=True)
    if target.exists():
        shutil.rmtree(target)
    shutil.copytree(staged_flake, target, symlinks=True)
    subprocess.run(
        [
            "nixos-enter",
            "--root",
            "/mnt",
            "-c",
            f"chown -R {username}:users /home/{username}/Frost",
        ],
        check=False,
        capture_output=True,
    )
    return target


def setup_persistence_and_keys() -> str:
    """Create /mnt/persist identity directories, generate host keys, and return age pubkey."""
    ssh_dir = Path("/mnt/persist/etc/ssh")
    sops_dir = Path("/mnt/persist/etc/sops")
    initrd_dir = Path("/mnt/persist/etc/secrets/initrd")

    for directory in (ssh_dir, sops_dir, initrd_dir):
        directory.mkdir(parents=True, exist_ok=True)

    host_ssh_key = Path("/etc/ssh/ssh_host_ed25519_key")
    if host_ssh_key.is_file():
        for key_file in Path("/etc/ssh").glob("ssh_host_*"):
            if key_file.is_file():
                shutil.copy2(key_file, ssh_dir / key_file.name)

    target_ssh_key = ssh_dir / "ssh_host_ed25519_key"
    if not target_ssh_key.is_file():
        subprocess.run(
            ["ssh-keygen", "-t", "ed25519", "-N", "", "-f", str(target_ssh_key)],
            check=True,
            capture_output=True,
            text=True,
        )

    dropbear_key = initrd_dir / "dropbear_ed25519_host_key"
    if not dropbear_key.is_file():
        subprocess.run(
            ["dropbearkey", "-t", "ed25519", "-f", str(dropbear_key)],
            check=True,
            capture_output=True,
            text=True,
        )

    identities_file = sops_dir / "identities.txt"
    age_identity = os.environ.get("AGE_IDENTITY", "")
    if age_identity:
        identities_file.write_text(f"{age_identity}\n", encoding="utf-8")
    elif not identities_file.exists():
        identities_file.touch()
    os.chmod(identities_file, 0o600)

    pub_key_data = (ssh_dir / "ssh_host_ed25519_key.pub").read_text(encoding="utf-8")
    age_proc = subprocess.run(
        ["ssh-to-age"],
        input=pub_key_data,
        capture_output=True,
        text=True,
        check=True,
    )
    return age_proc.stdout.strip()


def print_help() -> None:
    """Render Prism-formatted usage documentation."""
    ui.print_help(
        tagline="Declarative NixOS installer for Frost OS (Disko + persistence + Cachix)",
        usage=[
            "frost-install [host] [flake-uri] [options]",
        ],
        commands=[
            ("workstation", STARTER_HOSTS["workstation"]["desc"]),
            ("server", STARTER_HOSTS["server"]["desc"]),
        ],
        options=[
            ("--disk <path>", "Target block device (e.g. /dev/nvme0n1, /dev/sda)"),
            ("--swap <size>", "Btrfs swapfile size (e.g. 4G, 16G, 32G; auto-detected from RAM)"),
            ("--user <name>", "Starter user name (default: wanderer / frost)"),
            ("--hostname <name>", "System hostname (default: frost-workstation / frost-server)"),
            ("--keymap <layout>", "Keyboard layout for LUKS, Airlock & Hyprland (default: us)"),
            ("--nvidia <mode>", "NVIDIA driver: open, proprietary, or skip (auto-detected)"),
            ("-h, --help", "Show this help message and exit"),
        ],
        examples=[
            (
                'sudo nix --extra-experimental-features "nix-command flakes" run github:SpanishSyntax/Frost',
                "Launch the interactive TUI installer from a live NixOS ISO",
            ),
            (
                'sudo nix --extra-experimental-features "nix-command flakes" run github:SpanishSyntax/Frost#install -- workstation',
                "Pre-select workstation and customize disk, swap, keymap & user interactively",
            ),
            (
                'sudo nix --extra-experimental-features "nix-command flakes" run github:SpanishSyntax/Frost#install -- my-host github:user/fleet',
                "Deploy a custom host from a private fleet flake",
            ),
        ],
    )


def parse_args(argv: list[str]) -> argparse.Namespace:
    parser = argparse.ArgumentParser(add_help=False)
    parser.add_argument("host", nargs="?", default=None)
    parser.add_argument("flake", nargs="?", default=None)
    parser.add_argument("--disk", default=None)
    parser.add_argument("--swap", default=None)
    parser.add_argument("--user", default=None)
    parser.add_argument("--hostname", default=None)
    parser.add_argument("--keymap", default=None)
    parser.add_argument("--nvidia", choices=["open", "proprietary", "skip"], default=None)
    parser.add_argument("-h", "--help", action="store_true")
    return parser.parse_args(argv)


def main(argv: list[str] | None = None) -> int:
    args = parse_args(sys.argv[1:] if argv is None else argv)

    if args.help:
        print_help()
        return 0

    if os.geteuid() != 0:
        ui.error_panel(
            "Root Privileges Required",
            [
                "frost-install must be run as root (or via sudo).",
                "",
                "Try:",
                '  sudo nix --extra-experimental-features "nix-command flakes" run github:SpanishSyntax/Frost',
            ],
        )
        return 1

    if not Path("/sys/firmware/efi/efivars").is_dir():
        ui.error_panel(
            "UEFI Boot Required",
            [
                "Frost OS uses systemd-boot and GPT/EFI partitioning, but this",
                "machine appears to have booted the live ISO in Legacy BIOS mode.",
                "",
                "Reboot your PC, open the BIOS/UEFI boot menu, and select the",
                "UEFI entry for your NixOS USB drive before running frost-install.",
            ],
        )
        return 1

    configure_nix_env()

    ui.status_card(
        "FROST OS INSTALLER",
        details=[
            ("Default Flake", args.flake or detect_default_flake()),
            ("Binary Caches", "glacier.cachix.org, nix-community, tapes"),
        ],
        tip="Use ↑/↓ or j/k to navigate menus, Enter to accept defaults, q or Ctrl+C to abort.",
    )

    host, flake_uri = select_host_and_flake(args.host, args.flake)
    target_disk = select_target_disk(host, args.disk)
    swap_size = select_swap_size(host, args.swap)
    username, hostname = select_identity(host, args.user, args.hostname)
    keymap = select_keymap(host, args.keymap)
    nvidia_mode = select_nvidia_mode(host, args.nvidia)

    plan = InstallPlan(
        host=host,
        flake_uri=flake_uri,
        target_disk=target_disk,
        swap_size=swap_size,
        username=username,
        hostname=hostname,
        keymap=keymap,
        nvidia_mode=nvidia_mode,
    )

    layout_desc = STARTER_HOSTS.get(host, {}).get("layout", "Disko (host disko.nix)")
    confirm_details: list[tuple[str, str]] = [
        ("Target Host", f"{plan.host} ({plan.hostname})" if plan.hostname else plan.host),
        ("Flake URI", plan.flake_uri),
        ("Target Disk", plan.target_disk or "(declared in host disko.nix)"),
        ("Storage", layout_desc),
    ]
    if plan.swap_size:
        confirm_details.append(("Swapfile", plan.swap_size))
    if plan.username:
        confirm_details.append(("User", f"{plan.username} (initial password: frost)"))
    if plan.keymap:
        confirm_details.append(("Keyboard", plan.keymap))
    if plan.nvidia_mode in ("open", "proprietary"):
        confirm_details.append(("GPU Driver", f"NVIDIA ({plan.nvidia_mode})"))

    ui.status_card(
        "DESTRUCTIVE DISK WIPE CONFIRMATION",
        details=confirm_details,
        warning="ALL EXISTING DATA ON THE TARGET DISK WILL BE PERMANENTLY ERASED.",
        border_color="1;31",
    )

    if not ui.confirm(
        f"Wipe {plan.target_disk or 'target disk'} and install Frost OS ({plan.host})?",
        default=False,
    ):
        ui.warn("Installation aborted.")
        return 0

    tmp_root: Path | None = None
    try:
        staged_flake: Path | None = None
        default_disk = STARTER_HOSTS.get(plan.host, {}).get("disk", "")
        should_stage = (plan.host in STARTER_HOSTS) or bool(
            plan.target_disk and plan.target_disk != default_disk
        )

        if should_stage:
            tmp_root = Path(tempfile.mkdtemp(prefix="frost-install-"))
            with ui.spinner("Staging customized Frost flake..."):
                staged_flake = stage_flake(plan, tmp_root)
            install_flake = f"path:{staged_flake}"
            ui.success("Customized flake staged")
        else:
            install_flake = plan.flake_uri

        flake_target = f"{install_flake}#{plan.host}"

        # 1. Disko partitioning & formatting (direct TTY for interactive LUKS passphrase)
        ui.action(f"[1/4] Partitioning and formatting with Disko ({plan.host})...")
        cleanup_previous_mounts()
        if plan.host == "workstation":
            ui.info("Disko will prompt you to set a LUKS disk encryption passphrase.")
        subprocess.run(
            ["disko", "--mode", "disko", "--flake", flake_target],
            check=True,
        )
        ui.success("Disko partitioning and mount completed")

        # 2. Persistent storage directories, host keys & live Wi-Fi profiles
        with ui.spinner("[2/4] Setting up /mnt/persist, host keys, and Wi-Fi profiles..."):
            age_pubkey = setup_persistence_and_keys()
            wifi_count = copy_live_wifi_connections()
        ui.success("Persistent identity initialized")
        if wifi_count:
            ui.info(f"Copied {wifi_count} live ISO NetworkManager connection(s) into target system")
        ui.panel(
            f"HOST AGE PUBLIC KEY ({plan.host})",
            [age_pubkey],
            border_color="0;36",
        )

        # 3. NixOS installation (direct TTY so Cachix downloads & progress stream live)
        ui.action(f"[3/4] Installing NixOS ({flake_target})...")
        subprocess.run(
            [
                "nixos-install",
                "--flake",
                flake_target,
                "--no-root-passwd",
                "--option",
                "extra-substituters",
                EXTRA_SUBSTITUTERS,
                "--option",
                "extra-trusted-public-keys",
                EXTRA_TRUSTED_PUBLIC_KEYS,
            ],
            check=True,
        )

        # Persist the exact installed flake into ~/Frost for immediate `nh os switch`
        saved_flake: Path | None = None
        if staged_flake is not None and plan.host in STARTER_HOSTS and plan.username:
            with ui.spinner(f"Saving installed flake to /home/{plan.username}/Frost..."):
                saved_flake = save_installed_flake(staged_flake, plan.username)
            if saved_flake is not None:
                ui.success(f"Saved flake to /home/{plan.username}/Frost (ready for 'nh os switch')")

        # 4. Done!
        details: list[tuple[str, str]] = [
            ("Host", plan.hostname or plan.host),
            ("Disk", plan.target_disk or "(flake default)"),
        ]
        if saved_flake is not None:
            details.append(("Config", f"/home/{plan.username}/Frost  (rebuild with 'nh os switch')"))

        tip = "Remove the live USB and run 'reboot' to boot into Frost OS."
        if plan.host == "workstation":
            details.extend(
                [
                    ("Desktop", "Airlock → Hyprland + Caelestia"),
                    ("Login", f"{plan.username} / frost  (run 'passwd' after first login)"),
                    ("Keybinds", "Super+Enter: Launcher · Super+T: Term · Super+W: Web · Super+E: Files · Super+Q: Close"),
                ]
            )
            tip = "Remove the live USB and run 'reboot' to enter Airlock → Caelestia."
        elif plan.host == "server":
            details.append(("Login", f"{plan.username} / frost"))

        ui.status_card(
            "[4/4] INSTALLATION COMPLETE",
            details=details,
            tip=tip,
            border_color="1;32",
        )
        return 0

    except KeyboardInterrupt:
        ui.warn("Installation interrupted by user.")
        return 130
    except subprocess.CalledProcessError as exc:
        cmd_str = " ".join(str(x) for x in exc.cmd) if isinstance(exc.cmd, list) else str(exc.cmd)
        lines = [f"Command exited with status {exc.returncode}:", f"  {cmd_str}"]
        if exc.stderr:
            lines.append("")
            lines.extend(str(exc.stderr).strip().splitlines()[-8:])
        ui.error_panel("Installation Failed", lines)
        return exc.returncode or 1
    except (RuntimeError, OSError) as exc:
        ui.error_panel("Installation Failed", [str(exc)])
        return 1
    finally:
        if tmp_root is not None and tmp_root.exists():
            shutil.rmtree(tmp_root, ignore_errors=True)


if __name__ == "__main__":
    sys.exit(main())
