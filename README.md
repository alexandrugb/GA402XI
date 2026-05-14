# ASUS ROG Zephyrus G14 (GA402XI) — Fedora 44 KDE Setup

Ansible playbook for automated post-install configuration of **Fedora 44 KDE Plasma 6** on the ASUS ROG Zephyrus G14 (GA402XI).

## What it does

| Section | Description |
|---------|-------------|
| **Btrfs Snapshots** | Snapper configs for root + home, grub-btrfs for GRUB boot menu, DNF5 auto pre/post snapshots, Btrfs Assistant GUI |
| **NVIDIA** | RPM Fusion drivers, kernel params (`modeset=1`, `PreserveVideoMemoryAllocations`), CUDA runtime |
| **ROCm + Vulkan** | AMD 780M iGPU compute via Vulkan backend (`HSA_OVERRIDE_GFX_VERSION=11.0.0`) |
| **GPU Auto-Switch** | AC → Hybrid (RTX 4070 CUDA), Battery → Integrated (780M Vulkan). Automatic via udev + systemd |
| **Ollama** | LLM serving with auto GPU backend: `OLLAMA_VULKAN=1` on battery, CUDA on AC |
| **ASUS Utilities** | asusctl, supergfxctl, CoolerControl |
| **Docker** | Docker CE + NVIDIA Container Toolkit |
| **Power** | power-profiles-daemon, battery charge limit (80%), eco-safe tuning |
| **KDE Subvolumes** | `/var/lib/sddm` (prevents login issues on snapshot boot), `~/.config/BraveSoftware` (isolates browser data) |
| **Shell** | Zsh + Oh-My-Zsh + Powerlevel10k + useful aliases (snap-*, gpu-*, ollama-*) |
| **Brave Browser** | Native RPM from official repo (not Flatpak) |
| **Flatpaks** | Spotify, Ghostty, Flatseal |
| **CLI Tools** | gh-dash, television (tv), Radar |

## Hardware

| Component | Detail |
|-----------|--------|
| CPU | AMD Ryzen 9 7940HS (Phoenix, 8C/16T) |
| dGPU | NVIDIA RTX 4070 Mobile (8GB GDDR6X) |
| iGPU | AMD Radeon 780M (RDNA3, 12 CUs, Vulkan compute) |
| RAM | 32GB DDR5 |
| Storage | NVMe SSD, Btrfs |
| Display | 2560×1600 165Hz |

## Prerequisites

### 1. Install Fedora 44 KDE with Btrfs subvolumes

Follow the [SysGuides Fedora 42 snapshot guide](https://sysguides.com/install-fedora-42-with-snapshot-and-rollback-support) (works identically for Fedora 43/44). During Anaconda installation, create these subvolumes:

| Subvolume | Mount Point | Purpose |
|-----------|-------------|---------|
| `root` | `/` | Root filesystem (snapshot-enabled) |
| `home` | `/home` | User data (snapshot-enabled) |
| `opt` | `/opt` | Third-party software |
| `cache` | `/var/cache` | Package cache (excluded from snapshots) |
| `sddm` | `/var/lib/sddm` | KDE display manager (created by playbook if missing) |
| `log` | `/var/log` | System logs |
| `spool` | `/var/spool` | Print/mail queues |
| `tmp` | `/var/tmp` | Temporary files |

> **Important:** Do NOT create a separate `/boot` partition. Keep the kernel inside the Btrfs root so snapshots include it — this prevents kernel/initramfs mismatches after rollback.

### 2. Install Ansible

```bash
sudo dnf install ansible-core
```

### 3. First boot

After installing Fedora, update and reboot before running the playbook:

```bash
sudo dnf update
sudo reboot
```

## Usage

### Full run

```bash
sudo ansible-playbook setup_g14_kde.yml
```

### Run specific sections with tags

```bash
# Just Snapper/Btrfs setup
sudo ansible-playbook setup_g14_kde.yml --tags snapper

# Just GPU auto-switch
sudo ansible-playbook setup_g14_kde.yml --tags gpu

# Just Ollama
sudo ansible-playbook setup_g14_kde.yml --tags ollama

# Just Zsh/shell setup
sudo ansible-playbook setup_g14_kde.yml --tags zsh

# Just Brave browser subvolume
sudo ansible-playbook setup_g14_kde.yml --tags brave

# Just KDE-specific subvolumes
sudo ansible-playbook setup_g14_kde.yml --tags kde
```

### Override variables

```bash
# Skip Ollama installation
sudo ansible-playbook setup_g14_kde.yml -e install_ollama=false

# Install ROCm development headers
sudo ansible-playbook setup_g14_kde.yml -e install_rocm_devel=true

# Change battery charge limit
sudo ansible-playbook setup_g14_kde.yml -e battery_charge_limit=90
```

## After running the playbook

### Required steps

1. **Reboot** — activates NVIDIA kernel params and loads new modules
   ```bash
   sudo reboot
   ```

2. **Log out and back in** — activates `docker`, `render`, `video` group membership

3. **Configure Powerlevel10k** — sets up the Zsh prompt theme
   ```bash
   p10k configure
   ```

### Verify installation

```bash
~/check_system.sh
```

This runs a comprehensive health check covering NVIDIA, ROCm, Snapper, Vulkan, Docker, power management, GPU auto-switch, and Ollama.

## Day-to-day usage

### GPU switching

The GPU mode switches automatically based on power status:

| Power | GPU Mode | Ollama Backend | Profile |
|-------|----------|----------------|---------|
| **AC** | Hybrid (RTX 4070 available) | CUDA | Balanced |
| **Battery** | Integrated (780M only) | Vulkan | Power-saver |

Manual override:

```bash
gpu-ac          # Force AC mode (Hybrid + CUDA)
gpu-bat         # Force battery mode (Integrated + Vulkan)
gpu-status      # Show current GPU mode, power, Ollama env
gpu-watch       # Real-time nvidia-smi monitoring
```

### Btrfs snapshots

```bash
# List root snapshots
snap-list

# List home snapshots
snap-home

# Create a manual snapshot with description
snap-create "before risky change"

# Undo changes between snapshots N and M
snap-undo N..M

# View Btrfs disk usage
btrfs-usage
btrfs-df
```

DNF auto-snapshots happen automatically — every `dnf install/update/remove` creates a pre/post snapshot pair.

### Boot into a snapshot (rollback)

If something breaks:

1. Reboot and select **"Fedora Linux snapshots"** from the GRUB menu
2. Choose the snapshot you want to boot into (read-only)
3. Once booted, open **Btrfs Assistant** (GUI) → Snapper tab → Browse/Restore → select snapshot → **Restore**
4. Reboot again — system is rolled back

### Ollama

```bash
# Pull a model
ollama pull qwen2.5:7b

# Run interactively
ollama run qwen2.5:7b

# Force Vulkan mode (780M) regardless of power state
ollama-vulkan run qwen2.5:7b

# Force CUDA mode (RTX 4070)
ollama-gpu run qwen2.5:7b

# Check Ollama status
ollama-status
```

### Power management

```bash
eco-safe        # Power-saver + PCI runtime PM
eco-off         # Back to balanced
perf-mode       # Performance mode (asusctl + PPD)
beast-mode      # Maximum performance
battery         # Show battery status
charge-limit    # Show current charge limit
```

## File structure

```
.
├── setup_g14_kde.yml              # Main Ansible playbook (1380 lines)
├── files/
│   └── g14-eco-safe.sh            # PCI power management tuning
├── templates/
│   ├── check_system.sh.j2         # Health check script
│   ├── g14-gpu-switch.sh.j2       # GPU auto-switch (udev/systemd trigger)
│   └── zshrc.j2                   # Zsh config with aliases
├── .gitignore
└── README.md
```

## Playbook sections

| # | Section | Tags |
|---|---------|------|
| 1 | Assertions (Fedora 44+ check) | — |
| 2 | Repos (RPM Fusion, Docker, NVIDIA, ASUS, Brave) | `repos` |
| 3 | System groups | `groups` |
| 4 | DNF packages | `packages` |
| 5 | ROCm development (optional) | `rocm` |
| 6 | NVIDIA kernel params | `nvidia` |
| 7 | Power stack (PPD vs TuneD) | `power` |
| 8–10 | Docker + NVIDIA runtime | `docker` |
| 11 | Kernel sysctl tuning | `sysctl` |
| 12 | ASUS utilities config | `asus` |
| 13 | Battery charge limit | `battery` |
| 14 | Btrfs Snapper configs + timers | `snapper`, `btrfs` |
| 15 | DNF5 auto-snapshot actions | `snapper`, `btrfs` |
| 16 | grub-btrfs (boot menu snapshots) | `snapper`, `btrfs`, `grub` |
| 16b | KDE sddm subvolume | `snapper`, `btrfs`, `kde` |
| 16c | BraveSoftware subvolume | `snapper`, `btrfs`, `brave` |
| 17 | Eco-safe tuning script | `power` |
| 18 | GPU auto-switch | `gpu` |
| 19 | Ollama (Vulkan/CUDA) | `ollama` |
| 20 | Fonts (Meslo NF) | `fonts` |
| 21 | Zsh / Oh-My-Zsh / P10k | `zsh` |
| 22 | Flatpaks | `flatpak` |
| 23 | CLI tools (gh-dash, tv, radar) | `tools` |
| 24 | Health check script | `healthcheck` |

## Key variables

| Variable | Default | Description |
|----------|---------|-------------|
| `install_ollama` | `true` | Install Ollama LLM service |
| `install_rocm_devel` | `false` | Install ROCm development headers |
| `battery_charge_limit` | `80` | Stop charging at this % |
| `gpu_ac_mode` | `Hybrid` | GPU mode on AC power |
| `gpu_battery_mode` | `Integrated` | GPU mode on battery |
| `snapper_number_limit` | `50` | Max number-cleanup snapshots |
| `snapper_timeline_hourly` | `5` | Hourly snapshots to keep |
| `snapper_timeline_daily` | `7` | Daily snapshots to keep |
| `power_stack_default` | `ppd` | Power manager (`ppd` or `tuned`) |

## References

- [SysGuides: Fedora 42 Btrfs Snapshot & Rollback](https://sysguides.com/install-fedora-42-with-snapshot-and-rollback-support)
- [Harmonix78: Fedora 43 AMD 780M ROCm Setup](https://github.com/Harmonix78/fedora43-amd780m-setup)
- [Level1Techs: Arch + Secureboot for Ryzen AI Max](https://forum.level1techs.com/t/the-ultimate-arch-secureboot-guide-for-ryzen-ai-max-ft-hp-g1a-128gb-8060s-monster-laptop/230652)
- [grub-btrfs](https://github.com/Antynea/grub-btrfs) (pinned to v4.14)
- [ASUS Linux](https://asus-linux.org/)

## License

MIT
