#!/usr/bin/env bash
# Set up the whole desktop on Arch: packages, these dotfiles (symlinked), the shade shell
# (~/.config/quickshell) and the shade apps (built into ~/.local).
#
#   ./install.sh            everything
#   ./install.sh --no-pkgs        skip package installation (just link + clone + build)
#   ./install.sh --no-bootsplash  skip the arch-wall Plymouth boot splash (needs GRUB; edits
#                                 mkinitcpio.conf, /etc/default/grub, and on Lenovo the firmware logo)
#
# Files that would be replaced are moved to ~/.dotfiles-backup/<time>/ first. Safe to re-run.
set -euo pipefail
cd "$(dirname "$0")"
DOTFILES=$PWD
GH=https://github.com/fran2402
SHADE_APPS_DIR=${SHADE_APPS_DIR:-$HOME/Projects/shade-apps}
BACKUP=$HOME/.dotfiles-backup/$(date +%Y%m%d-%H%M%S)

say() { printf '\n\033[1m==> %s\033[0m\n' "$*"; }

backup() {   # move $1 (a real file/dir, not one of our links) out of the way
    [ -e "$1" ] || [ -L "$1" ] || return 0
    mkdir -p "$BACKUP/$(dirname "${1#"$HOME"/}")"
    mv "$1" "$BACKUP/${1#"$HOME"/}"
    echo "backed up ~/${1#"$HOME"/}"
}

PACMAN_PKGS=(
    # compositor and session
    hyprland hyprlock hyprsunset xdg-desktop-portal-hyprland polkit qt6-wayland qt6ct
    pipewire pipewire-pulse pipewire-alsa wireplumber networkmanager bluez bluez-utils
    brightnessctl power-profiles-daemon playerctl grim slurp wl-clipboard davfs2
    # shell (quickshell) and its scripts
    quickshell python python-yaml python-pillow python-cryptography python-dateutil
    python-gobject python-dbus python-fonttools python-sympy python-numpy pacman-contrib
    # apps and terminal
    kitty neovim zsh fzf zoxide thefuck eza bat fd rofi btop yazi sudo-rs
    # shade-apps build + runtime (see shade-apps/README.md)
    git cmake rust qt6-base qt6-declarative qt6-webengine qt6-positioning libmupdf ripgrep libarchive
    7zip udisks2 gvfs tesseract tesseract-data-eng ffmpeg mpv perl-image-exiftool libcups handbrake-cli
    # fonts (JetBrains Mono Nerd: the boot splash's log font)
    noto-fonts noto-fonts-emoji ttf-jetbrains-mono-nerd
)
AUR_PKGS=(maplemono-ttf clipse bibata-cursor-theme-bin)

install_pkgs() {
    say "packages"
    sudo pacman -S --needed --noconfirm "${PACMAN_PKGS[@]}"
    local aur
    aur=$(command -v paru || command -v yay || true)
    if [ -z "$aur" ]; then
        say "bootstrapping yay"
        sudo pacman -S --needed --noconfirm base-devel
        local tmp; tmp=$(mktemp -d)
        git clone --depth 1 https://aur.archlinux.org/yay-bin.git "$tmp/yay-bin"
        (cd "$tmp/yay-bin" && makepkg -si --noconfirm)
        rm -rf "$tmp"
        aur=yay
    fi
    "$aur" -S --needed --noconfirm "${AUR_PKGS[@]}"
}

install_ohmyzsh() {
    say "oh-my-zsh"
    if [ ! -d "$HOME/.oh-my-zsh" ]; then
        git clone --depth 1 https://github.com/ohmyzsh/ohmyzsh.git "$HOME/.oh-my-zsh"
    fi
    local custom=$HOME/.oh-my-zsh/custom/plugins
    [ -d "$custom/zsh-autosuggestions" ] || git clone --depth 1 https://github.com/zsh-users/zsh-autosuggestions "$custom/zsh-autosuggestions"
    [ -d "$custom/zsh-syntax-highlighting" ] || git clone --depth 1 https://github.com/zsh-users/zsh-syntax-highlighting "$custom/zsh-syntax-highlighting"
}

link_dotfiles() {
    say "linking dotfiles"
    while IFS= read -r -d '' src; do
        local rel=${src#"$DOTFILES/home/"} dst
        dst=$HOME/$rel
        [ "$(readlink "$dst" 2>/dev/null)" = "$src" ] && continue
        backup "$dst"
        mkdir -p "$(dirname "$dst")"
        ln -s "$src" "$dst"
        echo "linked ~/$rel"
    done < <(find "$DOTFILES/home" -type f -print0)
    fc-cache -f >/dev/null
}

clone_or_pull() {   # repo dir
    if [ -d "$2/.git" ]; then
        git -C "$2" pull --ff-only || echo "warning: could not update $2 (local changes?)"
    else
        backup "$2"
        mkdir -p "$(dirname "$2")"
        git clone "$GH/$1.git" "$2"
    fi
}

install_shade() {
    say "shade shell -> ~/.config/quickshell"
    clone_or_pull shade-shell "$HOME/.config/quickshell"
    say "shade apps -> $SHADE_APPS_DIR"
    clone_or_pull shade-apps "$SHADE_APPS_DIR"
    "$SHADE_APPS_DIR/install.sh" --all
}

install_bootsplash() {
    say "boot splash (Plymouth arch-wall)"
    if [ ! -f /etc/default/grub ] || ! command -v grub-mkconfig >/dev/null; then
        echo "note: skipped, the splash installer expects GRUB (see ~/.config/bootsplash/README.md)"
        return 0
    fi
    sudo "$HOME/.config/bootsplash/install.sh" || echo "warning: boot splash install failed"
}

finish() {
    say "finishing touches"
    # glass cursor (Bibata-Modern-Glass, used by hyprland.lua) made from Bibata-Modern-Classic
    if [ -d /usr/share/icons/Bibata-Modern-Classic ] && [ ! -d "$HOME/.local/share/icons/Bibata-Modern-Glass" ]; then
        python3 "$HOME/.config/hypr/make-glass-cursor.py" || echo "warning: glass cursor not made"
    fi
    # quickshell is the notification daemon
    systemctl --user mask --now dunst 2>/dev/null || true
    sudo systemctl enable --now NetworkManager bluetooth power-profiles-daemon 2>/dev/null || true
    [ "$(basename "${SHELL:-}")" = zsh ] || chsh -s "$(command -v zsh)" || true
    # Hypr-DarkWindow (window shaders in hyprland.lua; the config loads without it). hyprpm needs a running Hyprland.
    if command -v hyprpm >/dev/null && [ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]; then
        { hyprpm update && hyprpm add https://github.com/micha4w/Hypr-DarkWindow && hyprpm enable Hypr-DarkWindow; } \
            || echo "note: Hypr-DarkWindow not installed"
    else
        echo "note: inside Hyprland, run: hyprpm update && hyprpm add https://github.com/micha4w/Hypr-DarkWindow && hyprpm enable Hypr-DarkWindow"
    fi
}

[ -f /etc/arch-release ] || { echo "this installer is for Arch Linux" >&2; exit 1; }
PKGS=1 BOOTSPLASH=1
for arg in "$@"; do
    case $arg in
        --no-pkgs) PKGS=0 ;;
        --no-bootsplash) BOOTSPLASH=0 ;;
        *) echo "unknown option: $arg" >&2; exit 1 ;;
    esac
done
[ "$PKGS" = 1 ] && install_pkgs
install_ohmyzsh
link_dotfiles
install_shade
[ "$BOOTSPLASH" = 1 ] && install_bootsplash
finish
[ -d "$BACKUP" ] && echo "replaced files are in $BACKUP"
say "done: log into Hyprland (it starts 'qs -c wall' and 'qs -c shade')"
