#!/usr/bin/env bash
# Live progress of the rofi-files index rebuild (rofi-files.sh --rebuild).
# Usage: rofi-files-progress.sh          # watch until the rebuild finishes
#        rofi-files-progress.sh --start  # start a rebuild, then watch it
#
# The total is unknown until the walk ends, so the size of the previous
# index is used as the estimate (percent can exceed 100% if files were added).

cache_dir="${XDG_CACHE_HOME:-$HOME/.cache}/rofi-files"
rows="$cache_dir/rows"
tmp="$rows.tmp"
indexer="${0%/*}/rofi-files.sh"

running() { pgrep -f -- 'rofi-files\.sh --rebuild' >/dev/null; }

if [[ ${1:-} == --start ]]; then
  if running; then
    echo "rebuild already running"
  else
    before=$(date -r "$rows" +%s.%N 2>/dev/null || echo 0)
    setsid -f "$indexer" --rebuild >/dev/null 2>&1 </dev/null
    sleep 0.3
    if ! running && [[ $(date -r "$rows" +%s.%N 2>/dev/null) != "$before" ]]; then
      echo "done: $(wc -l < "$rows") files indexed in <0.3s"
      exit 0
    fi
  fi
fi

if ! running; then
  echo "no rebuild running. last index: $(wc -l < "$rows" 2>/dev/null || echo 0) files," \
       "updated $(date -r "$rows" '+%F %T' 2>/dev/null || echo never)"
  echo "start one with: $0 --start"
  exit 0
fi

total=$(wc -l < "$rows" 2>/dev/null || echo 0)
start=$(date +%s)
width=40
trap 'tput cnorm; echo; exit' INT TERM
tput civis

while running; do
  n=$(wc -l < "$tmp" 2>/dev/null || echo 0)
  el=$(( $(date +%s) - start ))
  rate=$(( el > 0 ? n / el : 0 ))
  if (( total > 0 )); then
    pct=$(( n * 100 / total )); (( pct > 100 )) && f=100 || f=$pct
    fill=$(( f * width / 100 ))
    bar=$(printf '%*s' "$fill" '' | tr ' ' '#')$(printf '%*s' $(( width - fill )) '' | tr ' ' '-')
    printf '\r[%s] %3d%%  %6d / ~%d files  %4ds  %5d files/s ' "$bar" "$pct" "$n" "$total" "$el" "$rate"
  else
    printf '\r%6d files  %4ds  %5d files/s ' "$n" "$el" "$rate"
  fi
  sleep 0.5
done

tput cnorm
echo
echo "done: $(wc -l < "$rows") files indexed in $(( $(date +%s) - start ))s"
