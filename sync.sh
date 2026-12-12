#!/usr/bin/env bash
# Copy the live configs listed in files.txt from $HOME into home/ (then review with git diff and commit).
set -euo pipefail
cd "$(dirname "$0")"
grep -vE '^\s*(#|$)' files.txt | while read -r p; do
    [ -e "$HOME/$p" ] || { echo "missing: ~/$p" >&2; continue; }
    mkdir -p "home/$(dirname "$p")"
    # bootsplash's theme images are sources, not wallpapers; firmware-logo-backup/ is this
    # machine's saved firmware variables
    rsync -aL --delete --delete-excluded \
        --include='bootsplash/theme/*.png' --include='bootsplash/archlinux-logo-source.png' \
        --exclude='firmware-logo-backup' \
        --exclude='.git' --exclude='.jukit' --exclude='__pycache__' \
        --exclude='*.bak*' --exclude='*.before-*' --exclude='*.orig*' --exclude='*_copy' \
        --exclude='*.jpg' --exclude='*.png' --exclude='*.jps' \
        --exclude='hyprmoncfg-monitors.lua' --exclude='.uuid' \
        "$HOME/$p" "home/$(dirname "$p")/"
done
