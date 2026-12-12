#!/bin/bash
# Show the splash for ~12 s without rebooting, with this boot's real log replayed and one
# made-up failure. Run from a text console (ctrl+alt+F3, log in), not from inside
# Hyprland:  sudo ~/.config/bootsplash/test.sh
set -euo pipefail
[[ $EUID == 0 ]] || { echo "run it with sudo: sudo $0" >&2; exit 1; }
plymouthd --mode=boot
plymouth show-splash
plymouth display-message --text="@@C0.00"      # clock from 0 (at boot, the initramfs hook sends plymouthd's start time)
for i in $(seq 0 20); do plymouth system-update --progress=$(( i * 5 )) 2>/dev/null || true; done &
/usr/local/bin/bootsplash-log &      # replays this boot's journal, then follows
sleep 6
plymouth display-message --text="@@F   9.999Failed to start Example Service."
plymouth display-message --text="@@S   9.999See 'systemctl status example.service' for details."
sleep 6
plymouth quit
wait
