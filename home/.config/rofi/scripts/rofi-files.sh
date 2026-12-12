#!/usr/bin/env bash
# rofi script mode: fuzzy-find files under $HOME, show elio's file icons,
# open the selection with its default application (xdg-open).
#
# elio-icons.tsv is elio 1.12.0's built-in icon rules (default theme + builtin
# file classes), flattened to: kind<TAB>key<TAB>glyph<TAB>color<TAB>png
# kind = name (exact lowercase filename) | suffix | ext | default
# The PNGs are the glyphs pre-rendered by render-elio-icons.py.
#
# For instant startup the rofi rows come from a cache that is rebuilt in the
# background after every launch. ~/Nextcloud is an rclone FUSE mount that
# takes ~30s to walk, so it has its own cache, refreshed at most every 10 min.

cache_dir="${XDG_CACHE_HOME:-$HOME/.cache}/rofi-files"
icon_map="${0%/*}/elio-icons.tsv"
rows="$cache_dir/rows"
nc_list="$cache_dir/nextcloud.list"

# fd exclude globs; a leading / anchors to $HOME. Toolchain caches would
# otherwise be ~75% of the list.
excludes=(Nextcloud /go/pkg /Android/Sdk)

open_path() {
  setsid -f xdg-open "$1" >/dev/null 2>&1
  exit 0
}

build_rows() {
  if [[ -d $HOME/Nextcloud ]] && [[ ! -e $nc_list || -n $(find "$nc_list" -mmin +10) ]]; then
    setsid -f flock -n "$cache_dir/.nc.lock" sh -c \
      'fd --type f --base-directory "$HOME" . Nextcloud > "$1.tmp" && mv "$1.tmp" "$1"' \
      _ "$nc_list" >/dev/null 2>&1 </dev/null
  fi

  {
    # --one-file-system: never descend into sshfs/rclone mounts (HABROK,
    # VIRGO, ...) - crawling them saturates the ssh link and stalls every
    # FUSE call, which makes Nautilus/gvfs hang on startup.
    fd --type f --one-file-system "${excludes[@]/#/--exclude=}" --base-directory "$HOME" .
    [[ -f $nc_list ]] && cat "$nc_list"
  } | LC_ALL=C awk -v map="$icon_map" '
    BEGIN {
      while ((getline l < map) > 0) { split(l, a, "\t"); icon[a[1] SUBSEP a[2]] = a[5] }
      def = "default" SUBSEP ""
    }
    {
      name = tolower($0); sub(/.*\//, "", name)
      k = "name" SUBSEP name
      if (!(k in icon)) {
        k = def
        if (match(name, /\.[^.]+\.[^.]+$/) && (("suffix" SUBSEP substr(name, RSTART)) in icon))
          k = "suffix" SUBSEP substr(name, RSTART)
        else if (match(name, /\.[^.]+$/) && (("suffix" SUBSEP substr(name, RSTART)) in icon))
          k = "suffix" SUBSEP substr(name, RSTART)
        else if (match(name, /.\.[^.]+$/) && (("ext" SUBSEP substr(name, RSTART + 2)) in icon))
          k = "ext" SUBSEP substr(name, RSTART + 2)
      }
      printf "%s\0icon\037%s\n", $0, icon[k]
    }'
}

mkdir -p "$cache_dir"

# background rebuild: atomically replace the cache
if [[ $1 == --rebuild ]]; then
  exec 9>"$cache_dir/.rows.lock"
  flock -n 9 || exit 0
  build_rows > "$rows.tmp" && mv "$rows.tmp" "$rows"
  exit 0
fi

# selection
case "${ROFI_RETV:-0}" in
  1) open_path "$HOME/$1" ;;
  2) # custom input: open it if it is a real path
     p="${1/#\~/$HOME}"
     [[ $p != /* ]] && p="$HOME/$p"
     [[ -e $p ]] && open_path "$p"
     exit 0 ;;
esac

printf '\0prompt\x1ffiles\n'
printf '\0no-custom\x1ffalse\n'

if [[ -s $rows && $icon_map -ot $rows ]]; then
  cat "$rows"
  setsid -f "$0" --rebuild >/dev/null 2>&1 </dev/null
else
  build_rows | tee "$rows"
fi
