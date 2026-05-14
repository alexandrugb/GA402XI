# Step-by-Step Guide: Fedora 44 KDE on ASUS G14 GA402XI

This is a complete walkthrough from a blank NVMe to a fully configured system with Btrfs snapshots, GPU auto-switching, and Ollama AI.

### What you do manually vs. what the playbook automates

| Manual (Fedora installer) | Automated (Ansible playbook) |
|---------------------------|------------------------------|
| Create EFI + Btrfs partitions | Install Snapper, grub-btrfs, Btrfs Assistant |
| Create base subvolumes (root, home, opt, cache, log, spool, tmp) | Create Snapper configs + `.snapshots` subvolumes |
| Install Fedora 44 KDE | Create `sddm` subvolume (KDE login safety) |
| First boot + `dnf update` | Create `BraveSoftware` subvolume (browser isolation) |
| | Configure DNF5 auto pre/post snapshots |
| | Set retention policies, timers, SELinux fixes |
| | Install NVIDIA, ROCm, Docker, Ollama, GPU switch, Zsh, etc. |

> **Phase 1 is the only manual part** — you create partitions and subvolumes in the installer because Ansible cannot repartition a running system. After that, the playbook handles everything else.

---

## Phase 1: Install Fedora 44 KDE

You have two options:

### Option A: Automated install with Kickstart (recommended)

The included `kickstart/ks.cfg` automates everything — partitions, subvolumes, user creation, and system update. You just boot and walk away.

**⚠️ WARNING: The Kickstart wipes the entire NVMe disk!**

#### Step 1: Flash the Fedora 44 KDE Live USB

```bash
sudo dd if=Fedora-KDE-Live-x86_64-44-*.iso of=/dev/sdX bs=4M status=progress
```

#### Step 2: Copy the Kickstart file to the USB

Mount the USB and copy `ks.cfg` to its root:

```bash
# Mount the USB (adjust device as needed)
sudo mount /dev/sdX1 /mnt
sudo cp kickstart/ks.cfg /mnt/
sudo umount /mnt
```

Or serve it over HTTP from another machine:

```bash
cd kickstart && python3 -m http.server 8080
```

#### Step 3: Boot and point to the Kickstart

Boot the ASUS G14 from USB (press **Escape** at boot for the BIOS boot menu).

At the GRUB menu, press **E** to edit the boot entry and append one of:

```
# If ks.cfg is on the USB root:
inst.ks=hd:LABEL=Fedora-KDE-Live-44:/ks.cfg

# If serving over HTTP (replace IP):
inst.ks=http://192.168.1.100:8080/ks.cfg
```

Press **Ctrl+X** to boot. The install runs unattended — partitions, subvolumes, user `alexandrubg`, system update, ansible-core + git + SSH pre-installed. The system reboots when done.

#### Step 4: First login

Log in as `alexandrubg` (locally or via SSH) and **set your password**:

```bash
passwd
```

A banner message will remind you of the next steps.

---

### Option B: Manual install (Anaconda)

If you prefer to control the install yourself:

#### 1.1 Download and boot

Download **Fedora 44 KDE Spin** ISO from [Fedora Spins](https://fedoraproject.org/spins/kde/) and flash it to a USB drive:

```bash
sudo dd if=Fedora-KDE-Live-x86_64-44-*.iso of=/dev/sdX bs=4M status=progress
```

Boot the ASUS G14 from the USB (press **Escape** at boot to reach the BIOS boot menu).

#### 1.2 Partition the disk

In the Anaconda installer, click the **three-dot menu (⋮)** → **Launch Storage Editor**.

Create two partitions:

| Partition | Size | Type | Mount Point |
|-----------|------|------|-------------|
| ESP | 1 GiB | EFI System Partition | `/boot/efi` |
| FEDORA | Remaining space | BTRFS | *(leave empty)* |

> **Do NOT create a separate /boot partition.** The kernel must stay inside Btrfs for complete snapshot rollback.

#### 1.3 Create Btrfs subvolumes

Inside the BTRFS volume, click the **three-dot menu (⋮)** on `top-level (btrfs subvolume)` → **Create subvolume** for each:

| Name | Mount Point |
|------|-------------|
| `root` | `/` |
| `home` | `/home` |
| `opt` | `/opt` |
| `cache` | `/var/cache` |
| `log` | `/var/log` |
| `spool` | `/var/spool` |
| `tmp` | `/var/tmp` |

> The playbook will create `sddm` (for KDE) and `BraveSoftware` subvolumes automatically post-install.

Click **Return to Installation** → verify the green checkmark → **Continue** → **Install**.

#### 1.4 First boot

After installation completes, reboot, create your user account, and log in.

Open **Konsole** and run:

```bash
sudo dnf install ansible-core git
sudo dnf update
sudo reboot
```

---

## Phase 2: Run the playbook

### 2.1 Install prerequisites

```bash
sudo dnf install ansible-core git
```

### 2.2 Clone the repo

```bash
cd ~/Downloads
git clone https://github.com/alexandrugb/GA402XI.git
cd GA402XI
```

### 2.3 Run

```bash
sudo ansible-playbook setup_g14_kde.yml
```

This takes ~10–20 minutes depending on internet speed. It installs packages, configures repos, sets up Snapper, builds grub-btrfs, configures GPU switching, Ollama, Docker, Zsh, and everything else.

### 2.4 Reboot

```bash
sudo reboot
```

### 2.5 Log out and back in

After reboot, **log out and log back in** to activate group membership (`docker`, `render`, `video`).

---

## Phase 3: Verify everything works

### 3.1 Run the health check

```bash
~/check_system.sh
```

You should see green ✅ for:
- NVIDIA driver + nvidia-smi
- ROCm devices (`/dev/kfd`, `/dev/dri/renderD*`)
- Snapper root + home configs
- snapper-timeline.timer + snapper-cleanup.timer
- DNF5 snapper actions
- grub-btrfsd
- Brave Browser (RPM)
- BraveSoftware subvolume
- GPU auto-switch path watcher
- Ollama
- Vulkan (780M)
- Docker + NVIDIA runtime

### 3.2 Configure Powerlevel10k

```bash
p10k configure
```

Follow the prompts to set up your Zsh theme.

### 3.3 Pull an Ollama model

```bash
ollama pull qwen2.5:7b
ollama run qwen2.5:7b
```

### 3.4 Verify GPU switching

```bash
# Check current state
gpu-status

# Should show:
#   - GPU mode: Hybrid (if on AC) or Integrated (if on battery)
#   - Ollama env: CUDA_VISIBLE_DEVICES=0 (AC) or OLLAMA_VULKAN=1 (battery)
```

Unplug the charger and wait a few seconds, then run `gpu-status` again — it should switch automatically.

### 3.5 Verify Snapper

```bash
# List root snapshots (should have at least 1 from the playbook run)
snap-list

# The DNF update you ran also created pre/post snapshots automatically
```

---

## Phase 4: Day-to-day usage

### GPU commands

```bash
gpu-ac              # Force Hybrid mode (RTX 4070 + CUDA)
gpu-bat             # Force Integrated mode (780M + Vulkan)
gpu-status          # Show GPU mode, power state, Ollama backend
gpu-watch           # Live nvidia-smi (AC mode only)
```

> GPU mode changes require **logout/login** to take full effect.

### Snapshot commands

```bash
snap-list           # List root snapshots
snap-home           # List home snapshots
snap-create "reason"  # Manual snapshot with description
snap-undo N..M      # Undo changes between snapshot N and M
btrfs-usage         # Disk space usage
btrfs-df            # Btrfs allocation info
```

### Automatic snapshots

You don't need to do anything — they happen automatically:

- **Every DNF transaction** creates a pre/post snapshot pair
- **Every hour** a timeline snapshot is created (root only, not home)
- **Daily cleanup** removes old snapshots per retention policy (keep 5 hourly, 7 daily, 2 weekly, 1 monthly)

### Rollback from a broken system

If your system won't boot after an update:

1. **Reboot** → at the GRUB menu, select **"Fedora Linux snapshots"**
2. **Pick the snapshot** you want (e.g., the one before the broken update)
3. **Boot into it** (read-only mode)
4. Open **Btrfs Assistant** (search in KDE app launcher)
5. Go to **Snapper** tab → **Browse/Restore** → select the snapshot → **Restore**
6. **Reboot** — your system is rolled back

### Ollama commands

```bash
ollama pull qwen2.5:7b       # Download a model
ollama run qwen2.5:7b        # Interactive chat (auto GPU)
ollama-vulkan run qwen2.5:7b # Force 780M Vulkan
ollama-gpu run qwen2.5:7b    # Force RTX 4070 CUDA
ollama-status                # Systemd service status
```

### Power commands

```bash
eco-safe            # Power-saver mode + PCI runtime PM
eco-off             # Back to balanced
perf-mode           # Performance profile
beast-mode          # Max performance (ASUS + PPD)
battery             # Show battery level
charge-limit        # Show charge limit threshold
temps               # Live temperature monitoring
```

### Brave Browser

Brave is installed as a native RPM (not Flatpak) for better performance. Its data lives in a separate Btrfs subvolume (`~/.config/BraveSoftware`), so it won't be affected by `/home` snapshot rollbacks.

Launch from the KDE app launcher or:

```bash
brave-browser
```

---

## Customization

### Change snapshot retention

Edit variables in the playbook and re-run:

```bash
sudo ansible-playbook setup_g14_kde.yml --tags snapper \
  -e snapper_timeline_hourly=10 \
  -e snapper_timeline_daily=14
```

### Change battery charge limit

```bash
sudo ansible-playbook setup_g14_kde.yml --tags battery \
  -e battery_charge_limit=90
```

### Disable Ollama

```bash
sudo ansible-playbook setup_g14_kde.yml -e install_ollama=false
```

### Add ROCm development headers

```bash
sudo ansible-playbook setup_g14_kde.yml --tags rocm \
  -e install_rocm_devel=true
```

### Re-run safely

The playbook is **idempotent** — you can re-run it anytime without breaking things. It skips steps that are already done.

---

## Troubleshooting

### NVIDIA driver not loading after reboot

```bash
# Check if kernel module is built
sudo akmods --force
sudo dracut --force
sudo reboot
```

### Snapper says "no config found"

```bash
sudo snapper -c root create-config /
sudo snapper -c home create-config /home
```

### GPU switch not triggering on AC/battery change

```bash
# Check the path watcher
systemctl status g14-gpu-switch.path

# Check the log
tail -20 /var/log/g14-gpu-switch.log

# Manual trigger
sudo /usr/local/sbin/g14-gpu-switch.sh ac    # or battery
```

### Ollama not using Vulkan on battery

```bash
# Check Ollama environment
systemctl show ollama --property=Environment

# Should contain OLLAMA_VULKAN=1 when on battery
# Force a switch
gpu-bat
sudo systemctl restart ollama
```

### grub-btrfs not showing snapshots in GRUB

```bash
# Regenerate GRUB config
sudo grub2-mkconfig -o /boot/grub2/grub.cfg

# Check the daemon
systemctl status grub-btrfsd

# Verify snapshots exist
snapper -c root list
```

### "sparse file not allowed" error at boot

This is harmless — GRUB can't write to `grubenv` on Btrfs. The playbook already runs `grub2-editenv - unset menu_auto_hide` to work around it. The GRUB menu will always be visible.
