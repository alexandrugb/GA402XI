#!/usr/bin/env bash
set -euo pipefail

# Enable PCI runtime power management
for f in /sys/bus/pci/devices/*/power/control; do
  echo auto > "$f" 2>/dev/null || true
done

# Audio power saving — AMD (covers both HDA and ACP variants)
for mod in snd_hda_intel snd_rn_pci_acp6x; do
  if [[ -e /sys/module/${mod}/parameters/power_save ]]; then
    echo 1 > /sys/module/${mod}/parameters/power_save || true
  fi
  if [[ -e /sys/module/${mod}/parameters/power_save_controller ]]; then
    echo Y > /sys/module/${mod}/parameters/power_save_controller || true
  fi
done

echo "eco-safe tuning applied"
exit 0
