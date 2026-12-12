#!/bin/bash
hyprctl dispatch exec "[workspace 1] kitty --class probekitty" >/dev/null
for i in $(seq 1 60); do
  out=$(hyprctl clients -j | jq -r '.[] | select(.class=="probekitty") | "\(.at[0]),\(.at[1]) \(.size[0])x\(.size[1]) float=\(.floating) fs=\(.fullscreen) ws=\(.workspace.id)"')
  [ -n "$out" ] && echo "t=$i $out"
  sleep 0.02
done
