# Getting Started

This guide walks through deploying a system using Frost, either as a standalone starter template or as an external Flake library in a private fleet configuration.

---

## Prerequisites

- **Nix** with experimental features enabled (`nix-command`, `flakes`) — on a stock NixOS live ISO, pass `--extra-experimental-features "nix-command flakes"` directly to `sudo nix ...`, or configure it persistently:
  ```bash
  mkdir -p ~/.config/nix
  echo "experimental-features = nix-command flakes" >> ~/.config/nix/nix.conf
  ```
- **NixOS target machine** or virtual machine with UEFI support, network connectivity, and **at least 4 GB RAM** (recommended for NixOS flake evaluation on the RAM-backed live ISO).
- A target disk device (you can confirm or pick your drive interactively during `frost-install`, e.g. `/dev/nvme0n1` or `/dev/sda`).

---

## Quick Install (Brand-New Machine from NixOS Live ISO)

Boot a UEFI NixOS live ISO, connect to the internet, and launch the interactive **Prism TUI** installer:

```bash
sudo nix --extra-experimental-features "nix-command flakes" run github:SpanishSyntax/Frost
```

Select `workstation` and your target disk from the arrow-key menu. After installation and reboot:
- Unlock LUKS with the passphrase you chose during Disko.
- Log into **Airlock → Hyprland + Caelestia** as `wanderer` / `frost`, then run `passwd` to change your password.

---

## Adoption Models

Frost supports two primary architectural workflows:

| Model | Repository Structure | Target Use Case |
| :--- | :--- | :--- |
| `starter-template` | `SpanishSyntax/Frost` (fork & clone) | Standalone desktop or single machine where host configuration and modules live together |
| `flake-library` | `inputs.frost` (external flake input) | Multi-machine private fleet with encrypted secrets, distinct hardware profiles, and decoupled git tracking |

---

## Workflow A: Standalone Starter Template

### 1. Clone the Repository

```bash
git clone https://github.com/SpanishSyntax/Frost.git ~/Frost
cd ~/Frost
```

### 2. Configure Starter Profiles

Frost ships with two pre-configured host archetypes:

- **Workstation** (`hosts/workstation/`): Hyprland Wayland compositor, Caelestia desktop shell, Airlock greeter, Wormhole portal, PipeWire low-latency audio, and LUKS + Btrfs Disko partitioning (starter user `wanderer`, default password `frost`).
- **Server** (`hosts/server/`): Headless server setup with OpenSSH, Docker OCI container runtime, and SATA Disko partitioning (starter user `frost`, default password `frost`).

Inspect `hosts/workstation/configuration.nix` or `hosts/server/configuration.nix` and enable the modules you need.

### 3. Set User Credentials

Edit `hosts/workstation/users.nix` (or change the starter password with `passwd` after first boot):

```nix
users.users.wanderer = {
  isNormalUser = true;
  extraGroups = [ "wheel" "networkmanager" "video" "audio" "render" ];
  initialPassword = "change-me-immediately";
  # openssh.authorizedKeys.keys = [ "ssh-ed25519 AAAA..." ];
};
```

### 4. Build and Switch

Test the configuration without permanently setting the bootloader generation:

```bash
nixos-rebuild test --flake .#workstation
```

Once verified, commit the generation to your bootloader:

```bash
sudo nixos-rebuild switch --flake .#workstation
```

---

## Workflow B: External Flake Library

In a private fleet repository, import Frost as an external Flake input. This cleanly decouples generic modules from private host identities and secrets.

### 1. Define `flake.nix`

```nix
{
  description = "Private Fleet NixOS Infrastructure";

  inputs = {
    frost.url = "github:SpanishSyntax/Frost";
    nixpkgs.follows = "frost/nixpkgs";
  };

  outputs = { self, frost, nixpkgs, ... } @ inputs: let
    inherit (frost.lib) mkSystem;
  in {
    nixosConfigurations = {
      workstation = mkSystem {
        host = "workstation";
        modules = [
          ./hosts/workstation/configuration.nix
        ];
        specialArgs = { inherit self; };
      };
    };
  };
}
```

### 2. Define `hosts/workstation/configuration.nix`

Because `mkSystem` automatically injects Frost's system modules, base configuration, and bootloader options, your host configuration only declares hardware and module toggles:

```nix
{ pkgs, ... }: {
  imports = [
    ./hardware-configuration.nix
    ./disko.nix
    ./users.nix
  ];

  frost = {
    desktop.wms.hyprland.enable = true;
    hardware.audio.pipewire.enable = true;
    hardware.peripherals.bluetooth.enable = true;
    security.auth.polkit.enable = true;
    system.runtime.home_manager.enable = true;
  };
}
```

### 3. Deploy

```bash
sudo nixos-rebuild switch --flake .#workstation
```
