#!/bin/bash
# Cycle: both -> laptop only -> external only -> both

STATE_FILE="/tmp/hypr_monitor_cycle"

MON1="eDP-1"
# First connected non-laptop output (HDMI-A-1, DP-2, ... depending on port)
MON2=$(hyprctl monitors all -j | jq -r --arg m "$MON1" '[.[] | select(.name != $m)][0].name // empty')

[ -z "$MON2" ] && exit 0

STATE=$(cat "$STATE_FILE" 2>/dev/null || echo all)

enable() {
    hyprctl eval "hl.monitor({ output = \"$1\", disabled = false, mode = \"preferred\", position = \"auto\", scale = 1 })"
}

disable() {
    hyprctl eval "hl.monitor({ output = \"$1\", disabled = true })"
}

case "$STATE" in
    all)
        # Only MON1. Pause hyprmoncfgd, otherwise it re-applies its profile
        # and turns the disabled monitor back on.
        systemctl --user stop hyprmoncfgd
        enable "$MON1"
        disable "$MON2"
        echo "mon1" > "$STATE_FILE"
        ;;
    mon1)
        # Only MON2
        enable "$MON2"
        disable "$MON1"
        echo "mon2" > "$STATE_FILE"
        ;;
    *)
        # Both: reload config to restore the hyprmoncfg layout
        hyprctl reload
        systemctl --user start hyprmoncfgd
        echo "all" > "$STATE_FILE"
        ;;
esac
