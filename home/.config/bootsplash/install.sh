#!/bin/bash
# Install the arch-wall boot splash:  sudo ~/.config/bootsplash/install.sh
# Safe to run again (e.g. after editing the theme). Undo with uninstall.sh.
set -euo pipefail
[[ $EUID == 0 && -n ${SUDO_USER:-} ]] || { echo "run it with sudo: sudo $0" >&2; exit 1; }
here=$(cd "$(dirname "$0")" && pwd)
user=$SUDO_USER
home=$(getent passwd "$user" | cut -d: -f6)
theme=/usr/share/plymouth/themes/arch-wall

echo ":: plymouth"
pacman -S --needed --noconfirm plymouth

echo ":: theme → $theme"
install -d "$theme"
install -m644 "$here"/theme/* "$theme"/
install -m755 "$here/bootsplash-install-bg" /usr/local/bin/bootsplash-install-bg
install -m755 "$here/bootsplash-log" /usr/local/bin/bootsplash-log
plymouth-set-default-theme arch-wall

echo ":: wallpaper watcher"
for u in "$here"/units/*; do
    sed -e "s|@USER@|$user|g" -e "s|@HOME@|$home|g" "$u" > "/etc/systemd/system/$(basename "$u")"
done
systemctl daemon-reload
systemctl enable --now bootsplash-wallpaper.path
systemctl enable bootsplash-log.service          # streams the boot log to the splash

install -Dm644 "$here/initcpio/install/bootsplash-clock" /etc/initcpio/install/bootsplash-clock
install -Dm644 "$here/initcpio/hooks/bootsplash-clock" /etc/initcpio/hooks/bootsplash-clock
rm -f "$theme"/ring.png "$theme"/dot.png          # spinner images from older versions

if ! grep -qE '^HOOKS=.*\bplymouth\b' /etc/mkinitcpio.conf; then
    echo ":: mkinitcpio: plymouth hook after udev (backup: /etc/mkinitcpio.conf.bootsplash-bak)"
    cp -n /etc/mkinitcpio.conf /etc/mkinitcpio.conf.bootsplash-bak
    sed -i -E '/^HOOKS=/ s/\budev\b/udev plymouth/' /etc/mkinitcpio.conf
    grep -qE '^HOOKS=.*\bplymouth\b' /etc/mkinitcpio.conf || { echo "could not add the hook; add 'plymouth' after 'udev' in HOOKS yourself" >&2; exit 1; }
fi
if ! grep -qE '^HOOKS=.*\bbootsplash-clock\b' /etc/mkinitcpio.conf; then
    echo ":: mkinitcpio: bootsplash-clock hook after plymouth (boot clock on the splash)"
    cp -n /etc/mkinitcpio.conf /etc/mkinitcpio.conf.bootsplash-bak
    sed -i -E '/^HOOKS=/ s/\bplymouth\b/plymouth bootsplash-clock/' /etc/mkinitcpio.conf
fi

if ! grep -qE '^GRUB_CMDLINE_LINUX_DEFAULT=.*\bsplash\b' /etc/default/grub; then
    echo ":: grub: 'splash' on the kernel command line (backup: /etc/default/grub.bootsplash-bak)"
    cp -n /etc/default/grub /etc/default/grub.bootsplash-bak
    sed -i -E 's/^(GRUB_CMDLINE_LINUX_DEFAULT=")(.*)"/\1\2 splash"/' /etc/default/grub
    grub-mkconfig -o /boot/grub/grub.cfg
fi

echo ":: grub: no 'Loading …' text, console output so the firmware logo stays up until the splash"
install -m755 "$here/bootsplash-grub-quiet" /usr/local/bin/bootsplash-grub-quiet
install -Dm644 "$here/bootsplash-grub-quiet.hook" /etc/pacman.d/hooks/bootsplash-grub-quiet.hook
if ! grep -q '^GRUB_TERMINAL_OUTPUT=' /etc/default/grub; then
    cp -n /etc/default/grub /etc/default/grub.bootsplash-bak
    echo 'GRUB_TERMINAL_OUTPUT=console    # bootsplash' >> /etc/default/grub
fi
/usr/local/bin/bootsplash-grub-quiet

if [[ -e /sys/firmware/efi/efivars/LBLDESP-871455d0-5576-4fb8-9865-af0824463b9e ]]; then
    echo ":: Lenovo firmware logo → arch logo"
    pacman -S --needed --noconfirm python-pillow
    python3 "$here/firmware-logo" on
fi

echo ":: background from the current wallpaper + initramfs"
rm -f "$theme/bg.png"                    # force the install + rebuild below
systemctl start bootsplash-wallpaper.service
echo ":: done — reboot to see it (or test it: sudo $here/test.sh, from a TTY)"
