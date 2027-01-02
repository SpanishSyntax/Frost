#!/usr/bin/env bash
set -euo pipefail

# Frost OS Declarative Installer

# Ensure child nix / disko / nixos-install invocations have flakes enabled and use Frost's binary caches
export NIX_CONFIG="
experimental-features = nix-command flakes
extra-substituters = https://glacier.cachix.org https://nix-community.cachix.org https://tapes.cachix.org https://cache.flox.dev
extra-trusted-public-keys = glacier.cachix.org-1:FsFpCwnVLYKA5n4ZFGMRkO/HNkM4I8dlOLetUlFoVfI= nix-community.cachix.org-1:mB9FSh9qf2dCimDSUo8Zy7bkq5CX+/rkCWyvRCYg3Fs= tapes.cachix.org-1:7kG+f53cmbxxASjiOPF9il5CQbNOVtgm676ld0lwP7U= flox-cache-public-1:7F4OyH7ZCnFhcze3fJdfyXYLQw/aV7GEed86nQ7IsOs=
${NIX_CONFIG:-}"

HOST="${1:-}"
if [ -n "${2:-}" ]; then
  FLAKE="$2"
elif [ -f "./flake.nix" ]; then
  FLAKE="."
else
  FLAKE="github:SpanishSyntax/Frost"
fi

if [ -z "${HOST}" ]; then
  echo "Usage: frost-install <host> [flake-uri]"
  echo ""
  echo "Available starter hosts in Frost:"
  echo "  - workstation  (Hyprland + Caelestia + Airlock, user: wanderer)"
  echo "  - server       (Headless Docker + OpenSSH, user: frost)"
  echo ""
  echo "Examples (from a NixOS live ISO):"
  echo "  sudo nix --extra-experimental-features \"nix-command flakes\" run github:SpanishSyntax/Frost#install -- workstation"
  echo "  sudo nix --extra-experimental-features \"nix-command flakes\" run github:SpanishSyntax/Frost#install -- my-host github:your-user/your-fleet"
  exit 1
fi

if [ "$(id -u)" -ne 0 ]; then
  echo "Error: frost-install must be run as root (or via sudo)." >&2
  exit 1
fi

# Determine expected default disk for Frost starter hosts
DEFAULT_DISK=""
case "${HOST}" in
  workstation) DEFAULT_DISK="/dev/nvme0n1" ;;
  server)      DEFAULT_DISK="/dev/sda" ;;
esac

echo "=================================================="
echo " Frost OS Automated Installer"
echo " Target Host: ${HOST}"
echo " Flake URI:   ${FLAKE}"
echo "=================================================="
echo ""
echo "Detected block devices:"
lsblk -d -p -e 7,11,1,252 -o NAME,SIZE,MODEL,TRAN
echo ""

TARGET_DISK=""
while true; do
  if [ -n "${DEFAULT_DISK}" ] && [ -b "${DEFAULT_DISK}" ]; then
    read -r -p "Target disk device [Enter for ${DEFAULT_DISK}, or enter e.g. /dev/sda]: " input_disk
    if [ -z "${input_disk}" ]; then
      TARGET_DISK="${DEFAULT_DISK}"
      break
    fi
  elif [ -n "${DEFAULT_DISK}" ]; then
    echo "Note: Default disk '${DEFAULT_DISK}' for '${HOST}' was not found on this machine."
    read -r -p "Enter target disk device from the list above (e.g. /dev/sda or /dev/nvme0n1): " input_disk
  else
    read -r -p "Target disk device [Enter to use flake default, or enter e.g. /dev/nvme0n1]: " input_disk
    if [ -z "${input_disk}" ]; then
      TARGET_DISK=""
      break
    fi
  fi

  if [ -b "${input_disk}" ]; then
    TARGET_DISK="${input_disk}"
    break
  fi
  echo "Error: '${input_disk}' is not a valid block device. Please try again." >&2
done

echo ""
echo "=================================================="
echo "WARNING: This will repartition and FORMAT the target drive using Disko."
echo "  Host:  ${HOST}"
echo "  Flake: ${FLAKE}"
if [ -n "${TARGET_DISK}" ]; then
  echo "  Disk:  ${TARGET_DISK}"
else
  echo "  Disk:  (declared in host disko.nix)"
fi
echo "All existing data on the target drive will be PERMANENTLY ERASED."
echo "=================================================="
echo ""
read -r -p "Are you sure you want to continue? [y/N] " confirm
case "${confirm}" in
  [yY][eE][sS]|[yY])
    echo "Proceeding with installation..."
    ;;
  *)
    echo "Installation aborted."
    exit 0
    ;;
esac

TMP_ROOT=""
cleanup() {
  if [ -n "${TMP_ROOT}" ] && [ -d "${TMP_ROOT}" ]; then
    rm -rf "${TMP_ROOT}"
  fi
}
trap cleanup EXIT

INSTALL_FLAKE="${FLAKE}"

# If user selected a non-default disk, stage a temporary copy of the flake and patch disko.nix
if [ -n "${TARGET_DISK}" ] && [ "${TARGET_DISK}" != "${DEFAULT_DISK}" ]; then
  echo "--> Staging temporary flake copy to target ${TARGET_DISK}..."
  TMP_ROOT="$(mktemp -d /tmp/frost-install-XXXXXX)"
  TMP_FLAKE="${TMP_ROOT}/flake"

  if [ -d "${FLAKE}" ] && [ -f "${FLAKE}/flake.nix" ]; then
    mkdir -p "${TMP_FLAKE}"
    cp -a "${FLAKE}/." "${TMP_FLAKE}/"
  else
    nix flake clone "${FLAKE}" --dest "${TMP_FLAKE}"
  fi
  rm -rf "${TMP_FLAKE}/.git"

  DISKO_FILE=""
  if [ -f "${TMP_FLAKE}/hosts/${HOST}/disko.nix" ]; then
    DISKO_FILE="${TMP_FLAKE}/hosts/${HOST}/disko.nix"
  elif [ -f "${TMP_FLAKE}/hosts/${HOST,,}/disko.nix" ]; then
    DISKO_FILE="${TMP_FLAKE}/hosts/${HOST,,}/disko.nix"
  fi

  if [ -z "${DISKO_FILE}" ]; then
    echo "Error: Could not locate hosts/${HOST}/disko.nix in flake to override target disk." >&2
    exit 1
  fi

  sed -i -E "s|(device = (lib\.mkDefault )?)\"/dev/[^\"]+\"|\1\"${TARGET_DISK}\"|" "${DISKO_FILE}"
  if ! grep -qF "${TARGET_DISK}" "${DISKO_FILE}"; then
    echo "Error: Failed to patch target disk '${TARGET_DISK}' into ${DISKO_FILE}." >&2
    exit 1
  fi

  INSTALL_FLAKE="path:${TMP_FLAKE}"
fi

# 1. Disko Partitioning and Formatting
echo "--> [1/4] Running Disko partitioning for ${HOST}..."
echo "    (If your host uses LUKS encryption, you will be prompted to set a disk passphrase.)"
disko --mode disko --flake "${INSTALL_FLAKE}#${HOST}"

# 2. Setup Persistent Directories & Cryptographic Secrets
echo "--> [2/4] Setting up persistent storage layer and host identity..."
mkdir -p /mnt/persist/etc/ssh
mkdir -p /mnt/persist/etc/sops
mkdir -p /mnt/persist/etc/secrets/initrd

# Copy installer SSH host keys if present, or generate fresh ed25519 host key
if [ -f /etc/ssh/ssh_host_ed25519_key ]; then
  cp -r /etc/ssh/ssh_host_* /mnt/persist/etc/ssh/ 2>/dev/null || true
fi

if [ ! -f /mnt/persist/etc/ssh/ssh_host_ed25519_key ]; then
  echo "Generating fresh ed25519 host key..."
  ssh-keygen -t ed25519 -N "" -f /mnt/persist/etc/ssh/ssh_host_ed25519_key
fi

# Generate Dropbear initrd key for remote LUKS unlock
if [ ! -f /mnt/persist/etc/secrets/initrd/dropbear_ed25519_host_key ]; then
  echo "Generating Dropbear initrd unlock key..."
  dropbearkey -t ed25519 -f /mnt/persist/etc/secrets/initrd/dropbear_ed25519_host_key
fi

# Initialize SOPS identity stub if provided, or prepare empty file
if [ -n "${AGE_IDENTITY:-}" ]; then
  echo "${AGE_IDENTITY}" >/mnt/persist/etc/sops/identities.txt
  chmod 600 /mnt/persist/etc/sops/identities.txt
elif [ ! -f /mnt/persist/etc/sops/identities.txt ]; then
  touch /mnt/persist/etc/sops/identities.txt
  chmod 600 /mnt/persist/etc/sops/identities.txt
fi

echo "--------------------------------------------------"
echo " Your age public key for ${HOST} is:"
echo "--------------------------------------------------"
ssh-to-age < /mnt/persist/etc/ssh/ssh_host_ed25519_key.pub
echo "--------------------------------------------------"

# 3. NixOS Installation
echo "--> [3/4] Installing NixOS via nixos-install..."
nixos-install --flake "${INSTALL_FLAKE}#${HOST}" --no-root-passwd

echo "=================================================="
echo "--> [4/4] Installation completed successfully!"
if [ "${HOST}" = "workstation" ]; then
  echo ""
  echo "Default login credentials:"
  echo "  Username: wanderer"
  echo "  Password: frost"
  echo ""
  echo "After rebooting and logging in, run 'passwd' to set your own password."
fi
echo "You can now reboot into your new Frost OS system."
echo "=================================================="
