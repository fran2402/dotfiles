# bootsplash — arch-wall Plymouth theme

Boot screen: the desktop wallpaper, blurred, with the Arch logo in the middle and below
it a progress line, a status line (the latest boot log line — "Mounted /boot", … — and the
time since the kernel started) and the last few units systemd is
starting.

    sudo ~/.config/bootsplash/install.sh     # install / reinstall after editing theme/
    sudo ~/.config/bootsplash/test.sh        # preview ~10 s (from a TTY, not Hyprland)
    sudo ~/.config/bootsplash/uninstall.sh   # back to the plain boot

## Following the wallpaper

`bootsplash-wallpaper.path` (system unit) watches `~/.config/quickshell/wall/config.json`.
On a change, `bootsplash-wallpaper.service` runs:

1. `make-bg` as you: `frost.py` turns the configured image into Hyprland's frosted glass
   (same dual-Kawase blur, contrast, vibrancy, brightness and grain as
   `decoration.blur` in hyprland.lua) at the panel resolution, into
   `~/.cache/bootsplash/bg.png`, and `palette.py` takes the wallpaper's Material You colours
   (the bar popups' `wallcolors.py` roles) into `~/.cache/bootsplash/palette`. Skipped if
   the image is unchanged. If you change the blur in hyprland.lua, copy the values to the
   top of frost.py.
2. `/usr/local/bin/bootsplash-install-bg` as root: copies it into
   `/usr/share/plymouth/themes/arch-wall/bg.png`, writes the palette into the
   `# @@palette` block of arch-wall.script (primary: progress line, brackets, cursor;
   tertiary: welcome line; neutrals in the primary hue: log text and clock; OK / FAILED /
   warning colours stay fixed) and recolours bar-fill.png. If anything differs it runs
   `mkinitcpio -P` (the theme is inside the initramfs). Takes ~10–20 s in the background.
3. `make-bg --stale`: the path unit misses changes while the service runs, so if the
   wallpaper changed meanwhile this exits 75 and systemd runs the update again.

## Boot log

`bootsplash-log.service` (`/usr/local/bin/bootsplash-log`) starts once the root file
system is up, follows this boot's journal from the start and sends each unit result
systemd would print on the console ("[  OK  ] Started …", "[FAILED] …") to the splash
with `plymouth display-message`. It exits when the splash closes. The initramfs part of
boot (before the journal exists) has no lines; at shutdown the splash shows what
systemd stops instead.

Status: `systemctl status bootsplash-wallpaper.service` / `journalctl -u bootsplash-wallpaper`.

## Files

| file | |
|---|---|
| theme/arch-wall.script | layout, animation and the log's look (Plymouth script) |
| bootsplash-log | journal → splash log stream |
| frost.py | Hyprland's blur, for the background |
| palette.py | the wallpaper's Material You colours for the splash |
| theme/*.png | logo (white, 576 px), progress bar |
| initcpio/ | `bootsplash-clock` initramfs hook (after `plymouth`): sends when plymouthd started (from `/proc/<pid>/stat`) so the splash clock counts from kernel start — plymouth has no clock of its own |
| archlinux-logo-source.png | the original logo the theme's logo.png is made from |
| units/ | systemd units; install.sh fills in @USER@ / @HOME@ |

## Before the splash: firmware logo and GRUB

- `firmware-logo on|off` swaps the Lenovo firmware logo for the Arch logo on the theme's
  dark colour, at the same spot the splash draws it. It uses the firmware's own custom
  logo feature: image at `/boot/EFI/Lenovo/Logo/mylogo_1920x1200.png`, EFI variables
  `LBLDESP` (on/off) and `LBLDVC` (image CRC). The originals are saved in `firmware-logo-backup/`.
  If you edit `theme/logo.png`, run `sudo ./firmware-logo on` again.
- `bootsplash-grub-quiet` deletes GRUB's "Loading Linux …" / "Loading initial ramdisk …"
  lines from `/etc/grub.d/10_linux` and rebuilds grub.cfg. A pacman hook
  (`/etc/pacman.d/hooks/bootsplash-grub-quiet.hook`) runs it again after every grub
  upgrade. `GRUB_TERMINAL_OUTPUT=console` stops GRUB from clearing the screen to black,
  so the firmware logo stays up until the splash replaces it.
