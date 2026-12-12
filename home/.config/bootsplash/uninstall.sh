#!/bin/bash
# Remove the arch-wall boot splash and go back to the plain boot:  sudo ~/.config/bootsplash/uninstall.sh
set -euo pipefail
[[ $EUID == 0 ]] || { echo "run it with sudo: sudo $0" >&2; exit 1; }
systemctl disable --now bootsplash-wallpaper.path 2>/dev/null || true
systemctl disable bootsplash-log.service 2>/dev/null || true
rm -f /etc/systemd/system/bootsplash-wallpaper.{path,service} /etc/systemd/system/bootsplash-log.service
rm -f /usr/local/bin/bootsplash-install-bg /usr/local/bin/bootsplash-log
systemctl daemon-reload
sed -i -E '/^HOOKS=/ { s/ bootsplash-clock\b//; s/ plymouth\b// }' /etc/mkinitcpio.conf
rm -f /etc/initcpio/install/bootsplash-clock /etc/initcpio/hooks/bootsplash-clock
sed -i -E '/^GRUB_CMDLINE_LINUX_DEFAULT=/ s/ splash\b//' /etc/default/grub
[[ -e /sys/firmware/efi/efivars/LBLDESP-871455d0-5576-4fb8-9865-af0824463b9e ]] &&
    python3 "$(dirname "$0")/firmware-logo" off
rm -f /etc/pacman.d/hooks/bootsplash-grub-quiet.hook /usr/local/bin/bootsplash-grub-quiet
sed -i '/^GRUB_TERMINAL_OUTPUT=console    # bootsplash$/d' /etc/default/grub
pacman -S --noconfirm grub          # reinstall: restores the stock 10_linux ("Loading …" lines)
plymouth-set-default-theme bgrt 2>/dev/null || true
rm -rf /usr/share/plymouth/themes/arch-wall
grub-mkconfig -o /boot/grub/grub.cfg
mkinitcpio -P
echo "removed (the plymouth package is still installed: pacman -Rns plymouth)"
