#!/bin/bash
# SUPER+L quake terminal: a kitty panel dropping from the top, over waybar.
#   up      -> close it (Hyprland fades it out), then start the next one hidden
#   hidden  -> show the one waiting (its shell already started, so the prompt is there at once)
#   neither -> start one shown (first use; also `quake.sh --prewarm` at login starts one hidden)
# Each show is a fresh shell. Hiding closes instead of kitty's own hide, which unmaps the panel in
# one frame; closing lets Hyprland fade it out like the shade pop-ups.
# Glass: the frosted wallpaper bootsplash renders (frost.py: Hyprland's blur, brightness and
# grain, kept current by bootsplash-wallpaper) as kitty's background, pinned top-left like the
# screen. Hyprland's own blur can't do it: it drops the blur the instant a layer closes, so the
# glass would vanish instead of fading.
panel() {   # panel [extra args]: one kitty single-instance panel in the quake group
    kitty +kitten panel --single-instance --instance-group=quake \
        --app-id=quake --edge=top --layer=overlay --lines=25 \
        --exclusive-zone=-1 --override-exclusive-zone \
        --focus-policy=exclusive \
        -o background_opacity=1 \
        -o background_image="$HOME/.cache/bootsplash/bg.png" -o background_image_layout=clamped \
        "$@"
}
prewarm() { panel --start-as-hidden >/dev/null 2>&1 & }
# a quake kitty running with no panel up = one waiting hidden (the group is a single instance, so
# launching another would only add a second hidden window to it)
waiting() { pgrep -u "$UID" -f -- "^kitty \+kitten panel .*--instance-group=quake" >/dev/null; }

if [[ $1 == --prewarm ]]; then
    waiting || prewarm
    exit
fi

# shown: close it (a closing panel stays listed while it fades: only a live kitty counts)
for pid in $(hyprctl layers -j | jq -r '.[].levels[][] | select(.namespace == "quake") | .pid'); do
    if kill "$pid" 2>/dev/null; then
        while kill -0 "$pid" 2>/dev/null; do sleep 0.05; done   # gone before the next single instance
        prewarm
        exit
    fi
done

# hidden one waiting: show it; else start one shown
if waiting; then
    panel --toggle-visibility >/dev/null 2>&1
else
    panel >/dev/null 2>&1 &
fi
