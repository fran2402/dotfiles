# My dotfiles

Arch + Hyprland 0.57 (Lua config) with the **shade** desktop:

- [shade-shell](https://github.com/fran2402/shade-shell): the Quickshell shell (bar, drawer, launcher, notifications, lock), lives in `~/.config/quickshell`
- [shade-apps](https://github.com/fran2402/shade-apps): Qt Quick apps (Files, PDF Viewer, Text Editor, Writer, Sheets, Slides, Photos, Develop, Studio, Video Player, Video Editor, Audio, Encoder, Organizer, Weather, Printers, Settings)
- this repo: hypr, kitty, nvim (NvChad), zsh (oh-my-zsh), rofi, yazi, btop, clipse, Phosphor fonts,
  and the `arch-wall` Plymouth boot splash (`~/.config/bootsplash`, see its README)

## Install

```sh
git clone https://github.com/fran2402/dotfiles ~/Projects/dotfiles
~/Projects/dotfiles/install.sh            # --no-pkgs: skip pacman/AUR, --no-bootsplash: skip the boot splash
```

It installs the packages (pacman + yay), oh-my-zsh, symlinks everything in `home/` into `$HOME`
(anything it would replace goes to `~/.dotfiles-backup/<time>/`), clones shade-shell into
`~/.config/quickshell` and shade-apps into `~/Projects/shade-apps` (`SHADE_APPS_DIR` to change) and builds them,
then installs the boot splash with `sudo ~/.config/bootsplash/install.sh` (GRUB only: it adds the `plymouth` and
`bootsplash-clock` initramfs hooks, `splash` to the kernel command line, quiets GRUB, and on Lenovo laptops
swaps the firmware logo).
Re-running it updates the repos and relinks.

## Update this repo from the live system

```sh
./sync.sh && git diff      # copies what files.txt lists from $HOME into home/
```

## Screenshots:
<img width="1918" height="1198" alt="screenshot1" src="https://github.com/user-attachments/assets/2d75f72d-21a8-4c8d-bd08-c88dde8f4561" />
<img width="1918" height="1198" alt="screenshot2" src="https://github.com/user-attachments/assets/0ad37d3b-b3fc-4c2a-9a6a-a9bfcf9a5b27" />
<img width="1918" height="1198" alt="screenshot3" src="https://github.com/user-attachments/assets/024759b9-c990-4846-9923-8a9d96e9124f" />
<img width="1914" height="1195" alt="screenshot4" src="https://github.com/user-attachments/assets/9cf38f35-bcee-48df-9d62-2880c095817b" />
