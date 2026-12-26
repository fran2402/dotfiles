# shade.zsh-theme
#
# Every prompt is a block with a rail down its left edge:
#
#   | ~ › Projects › [ thesis ] › tracers   skew-spectrum ↑2 ▮▮▮▮     ↩ results/  [✓ PR #14 · 3/3]  08:46
#   | ❯
#
# While you type and while the command runs, the rail is lit in the repo's colour
# (orange during a rebase or merge). When the command ends the rail turns green or
# red, wherever the block has scrolled to by then. This uses kitty's image
# placeholders: each rail cell shows the image with the block's id, and that image
# is sent again in the result's colour. Lines shade prints itself (repo card, notes,
# ls, PR card, did-you-mean) carry the rail too; other programs' output starts at the
# margin. Outside kitty the rail is plain text and can't change after the fact.
#
# This file draws the prompt; ../shade/blocks.zsh prints the cards and notes, and
# ../shade/keys.zsh has ctrl-t jump, the ctrl-g conflict keys and did-you-mean.
# Colours come from kitty's current-theme.conf (palette indices for text, mixes of
# them for rails and chip tints) and follow it when it changes.

zmodload zsh/datetime
zmodload -F zsh/stat b:zstat
autoload -Uz add-zsh-hook add-zle-hook-widget
setopt prompt_subst

# the env is shown in the prompt; keep venv's activate/deactivate from rewriting PS1
export VIRTUAL_ENV_DISABLE_PROMPT=1
unset _OLD_VIRTUAL_PS1

typeset -g SHADE_DIR=${${(%):-%x}:A:h:h}/shade
typeset -g _shade_cache=${XDG_CACHE_HOME:-$HOME/.cache}/shade-zsh
[[ -d $_shade_cache ]] || mkdir -p -- $_shade_cache

# Phosphor icons (kitty.conf symbol_maps these codepoints to the Phosphor font) and the kitty placeholder
typeset -gA _si=(
  folder $'\ue24a'  branch $'\ue278'  env   $'\ue1da'  jobs  $'\ue270'  user  $'\ue4c2'
  check  $'\ue182'  x      $'\ue4f6'  clock $'\ue19a'  merge $'\ue280'  warn  $'\ue4e0'
  back   $'\ue024'  last   $'\ue1a0'  pr    $'\ue282'  queue $'\ue2b2'
  rail   $'\U0010eeee'
)

typeset -gi _shade_kitty=0
[[ $TERM == xterm-kitty && -n $KITTY_WINDOW_ID && -z $TMUX && -z $SSH_CONNECTION ]] && _shade_kitty=1

# ---------------------------------------------------------------- palette

typeset -gA _sc
typeset -g  _shade_palette_file=${XDG_CONFIG_HOME:-$HOME/.config}/kitty/current-theme.conf
typeset -g  _shade_palette_mtime=

# $1 $2 colours, $3 weight of $1 in percent → REPLY=#rrggbb
_shade_mix() {
  local a=${1#\#} b=${2#\#}
  local -i w=$3 i
  REPLY='#'
  for i in 1 3 5; do
    REPLY+=${(l:2::0:)$(( [##16] (16#${a[i,i+1]} * w + 16#${b[i,i+1]} * (100 - w)) / 100 ))}
  done
}

_shade_palette() {
  local -a st
  zstat -A st +mtime -- $_shade_palette_file 2>/dev/null || st=(0)
  [[ $st[1] == $_shade_palette_mtime ]] && return
  _shade_palette_mtime=$st[1]

  _sc=(bg '#161710' 0 '#22221c' 1 '#fd9976' 2 '#9cc86c' 3 '#c9ba4c' 4 '#b9be71' 5 '#80c8b2'
       6 '#2bd2c2' 7 '#bebfb1' 8 '#5b5c4f' 9 '#ffbba4' 10 '#afe07b' 11 '#e2d059' 12 '#d2d88a'
       13 '#9ae3cb' 14 '#37ebda' 15 '#eeefe8')
  if [[ -r $_shade_palette_file ]]; then
    local k v rest
    while read -r k v rest; do
      case $k in
        (background)  _sc[bg]=$v ;;
        (color<0-15>) _sc[${k#color}]=$v ;;
      esac
    done < $_shade_palette_file
  fi

  _shade_mix $_sc[1]  $_sc[3]  50; _sc[warn]=$REPLY     # rebase / merge in progress
  _shade_mix $_sc[5]  $_sc[bg] 60; _sc[ok]=$REPLY       # finished blocks
  _shade_mix $_sc[1]  $_sc[bg] 66; _sc[fail]=$REPLY
  _shade_mix $_sc[8]  $_sc[bg] 70; _sc[idle]=$REPLY     # empty enter, ^C at the prompt
  _shade_mix $_sc[7]  $_sc[bg] 55; _sc[mute]=$REPLY     # path before the repo
  _shade_mix $_sc[8]  $_sc[bg] 75; _sc[border]=$REPLY   # card frames
  _shade_mix $_sc[warn] $_sc[bg] 55; _sc[wborder]=$REPLY
  local c
  for c in 1 3 5 13; do _shade_mix $_sc[$c] $_sc[bg] 20; _sc[t$c]=$REPLY; done   # chip tints
  _shade_imgs=()
  _shade_cellid=()
}

# ---------------------------------------------------------------- the rail

typeset -gA _shade_imgs   # colour → base64 of a solid 4×36 px RGB image: kitty fits it to the cell as a thin full-height bar
                          # (big enough that scaling doesn't blur its ends into a seam between rows)

# $1 block id, $2 colour: (re)send the block's image; every rail cell of the block shows it
_shade_paint() {
  (( _shade_kitty && $1 )) || return
  local px=${_shade_imgs[$2]}
  if [[ -z $px ]]; then
    local t='ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/' h=${2#\#}
    local -i n=$(( 16#$h ))
    px=${t[1+(n>>18&63)]}${t[1+(n>>12&63)]}${t[1+(n>>6&63)]}${t[1+(n&63)]}   # one pixel = 3 bytes = 4 chars
    px=${(pl:576::$px:)}   # 144 pixels
    _shade_imgs[$2]=$px
  fi
  print -rn -- $'\e_Ga=T,U=1,i='$1',f=24,s=4,v=36,c=1,r=1,q=2;'$px$'\e\\' >$TTY
}

# diff-bar cells: a rounded rectangle per colour, drawn once as a 12×24 px RGBA image
# (ids from 0x800000 up; block ids stay below it)
typeset -gA _shade_cellid
typeset -gi _shade_cellk=0

_shade_cell_send() {   # $1 id, $2 colour
  local h=${(L)2#\#} hex= on off='00000000' t='ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/'
  on=${h}ff
  local -i x y n i
  for (( y = 0; y < 24; y++ )); do
    for (( x = 0; x < 12; x++ )); do
      if (( x >= 1 && x <= 10 && y >= 5 && y <= 18 )) && ! (( (x == 1 || x == 10) && (y == 5 || y == 18) )); then
        hex+=$on
      else
        hex+=$off
      fi
    done
  done
  local b64=
  for (( i = 1; i <= $#hex; i += 6 )); do      # 1152 bytes: a whole number of 3-byte groups
    n=$(( 16#${hex[i,i+5]} ))
    b64+=${t[1+(n>>18&63)]}${t[1+(n>>12&63)]}${t[1+(n>>6&63)]}${t[1+(n&63)]}
  done
  print -rn -- $'\e_Ga=T,U=1,i='$1',f=32,s=12,v=24,c=1,r=1,q=2;'$b64$'\e\\' >$TTY
}

# hex bytes → REPLY base64
_shade_b64hex() {
  local h=$1 t='ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/' out=
  local -i i n rem=$(( ($#1 / 2) % 3 ))
  (( rem == 1 )) && h+=0000
  (( rem == 2 )) && h+=00
  for (( i = 1; i <= $#h; i += 6 )); do
    n=$(( 16#${h[i,i+5]} ))
    out+=${t[1+(n>>18&63)]}${t[1+(n>>12&63)]}${t[1+(n>>6&63)]}${t[1+(n&63)]}
  done
  (( rem == 1 )) && out="${out[1,-3]}=="
  (( rem == 2 )) && out="${out[1,-2]}="
  REPLY=$out
}

# the terminal's cell size in pixels (chip ends are drawn to it exactly); asked again when the grid changes
typeset -gi _shade_cw=0 _shade_ch=0 _shade_gcols=0 _shade_glines=0
_shade_cellpx() {
  (( _shade_kitty )) || return
  (( COLUMNS == _shade_gcols && LINES == _shade_glines && _shade_cw )) && return
  _shade_gcols=$COLUMNS _shade_glines=$LINES
  local r= c
  print -rn -- $'\e[16t' >$TTY
  # read -k takes raw characters from the terminal (a plain read would wait for a newline)
  while read -rs -k 1 -t 0.3 c; do
    r+=$c
    [[ $c == t ]] && break
  done
  [[ $r == *$'\e'\[6\;*t ]] || return
  r=${${r##*\[6;}%t}
  local -i ch=${r%%;*} cw=${r##*;}
  (( ch > 0 && cw > 0 )) || return
  if (( ch != _shade_ch || cw != _shade_cw )); then
    _shade_ch=$ch _shade_cw=$cw
    local k
    for k in ${(k)_shade_cellid}; do [[ $k == cap* ]] && unset "_shade_cellid[$k]"; done
  fi
}

# one end of a chip: squircle corners (superellipse, n = 4) on the outer side, filled toward the text
_shade_cap_send() {   # $1 id, $2 colour, $3 L or R
  local h=${(L)2#\#} hex=
  local -i W=$_shade_cw H=$_shade_ch x y sx sy cnt
  local -F r=$(( H * 0.38 )) px py dx dy
  (( r > W )) && r=W
  for (( y = 0; y < H; y++ )); do
    for (( x = 0; x < W; x++ )); do
      cnt=0
      for (( sy = 0; sy < 3; sy++ )); do
        for (( sx = 0; sx < 3; sx++ )); do
          px=$(( x + (sx + 0.5) / 3.0 )) py=$(( y + (sy + 0.5) / 3.0 ))
          [[ $3 == R ]] && px=$(( W - px ))
          if (( px >= r )); then (( cnt++ )); continue; fi
          dx=$(( (r - px) / r ))
          if   (( py < r ));     then dy=$(( (r - py) / r ))
          elif (( py > H - r )); then dy=$(( (py - H + r) / r ))
          else (( cnt++ )); continue
          fi
          (( dx*dx*dx*dx + dy*dy*dy*dy <= 1.0 )) && (( cnt++ ))
        done
      done
      hex+=$h${(l:2::0:)$(( [##16] cnt * 255 / 9 ))}
    done
  done
  _shade_b64hex $hex
  print -rn -- $'\e_Ga=T,U=1,i='$1',f=32,s='$W',v='$H',c=1,r=1,q=2;'$REPLY$'\e\\' >$TTY
}

# $1 background, $2 text colour, $3 content (prompt-escaped) → REPLY: a chip with squircle ends
_shade_chip() {
  local l r
  if (( _shade_kitty && _shade_cw )); then
    local side key id
    for side in L R; do
      key="cap$side$1" id=${_shade_cellid[$key]}
      if [[ -z $id ]]; then
        id=$(( 0x800000 | (($$ & 255) << 12) | (++_shade_cellk & 4095) ))
        _shade_cellid[$key]=$id
        _shade_cap_send $id $1 $side
      fi
      _shade_idfg $id
      if [[ $side == L ]]; then l="%{$REPLY%}$_si[rail]%{"$'\u0305\u0305\e[39m'"%}"
      else                      r="%{$REPLY%}$_si[rail]%{"$'\u0305\u0305\e[39m'"%}"
      fi
    done
  else
    l="%F{$1}"$'\ue0b6'"%f" r="%F{$1}"$'\ue0b4'"%f"
  fi
  REPLY="$l%K{$1}%F{$2}$3%k%f$r"
}

# $1 colour → REPLY: one bar cell for PROMPT
_shade_cell_p() {
  if (( ! _shade_kitty )); then REPLY="%F{$1}▮%f"; return; fi
  local id=${_shade_cellid[$1]}
  if [[ -z $id ]]; then
    id=$(( 0x800000 | (($$ & 255) << 12) | (++_shade_cellk & 4095) ))
    _shade_cellid[$1]=$id
    _shade_cell_send $id $1
  fi
  _shade_idfg $id
  # explicit row 0 / column 0 marks: otherwise kitty reads a neighbouring cell with the same id as column 1
  REPLY="%{$REPLY%}$_si[rail]%{"$'\u0305\u0305\e[39m'"%}"
}

# kitty reads a placeholder's foreground colour as the image id
_shade_idfg() { REPLY=$'\e[38;2;'$(( $1 >> 16 & 255 ))';'$(( $1 >> 8 & 255 ))';'$(( $1 & 255 ))'m' }

# rail cell for PROMPT ($1 block id, $2 fallback colour index)
_shade_rail_p() {
  if (( _shade_kitty )); then _shade_idfg $1; REPLY="%{$REPLY%}$_si[rail]%{"$'\e[39m'"%}"
  else REPLY="%F{$2}▎%f"
  fi
}

# rail cell for printed lines, in the running block
_shade_rail_raw() {
  if (( _shade_kitty )); then _shade_idfg ${1:-$_shade_bid}; REPLY=$REPLY$_si[rail]$'\e[39m'
  else REPLY=$'\e[38;5;8m▎\e[39m'
  fi
}

# print prompt-escaped lines inside the running block
_shade_say() {
  _shade_rail_raw
  local line
  (( ${_shade_box_pid:-0} )) && print -rn -- $'\e]7703;raw\a'    # already boxed: the command box steps aside
  for line in "$@"; do print -rP -- "$REPLY $line"; done
  (( ${_shade_box_pid:-0} )) && print -rn -- $'\e]7703;end\a'
  return 0
}

# ---------------------------------------------------------------- git

typeset -g  _shade_top _shade_gitdir
typeset -g  _sg_branch _sg_upstream _sg_op _sg_step
typeset -gi _sg_detached _sg_ahead _sg_behind _sg_mod _sg_new _sg_conf _sg_ins _sg_del

# $1 dir → REPLY = its path inside the repo ("" at the root, "/a/b" below); fails outside it
_shade_rel() {
  [[ -n $_shade_top ]] || return 1
  local d=${1:A}
  [[ $d == $_shade_top(|/*) ]] || return 1
  REPLY=${d#$_shade_top}
}

_shade_scan() {
  local out
  if out=$(git rev-parse --show-toplevel --absolute-git-dir 2>/dev/null); then
    _shade_top=${out%%$'\n'*} _shade_gitdir=${out##*$'\n'}
  else
    _shade_top= _shade_gitdir=
  fi
}

# branch, ahead/behind, changed/new/conflicted files, lines added/removed against HEAD
_shade_git_status() {
  _sg_branch= _sg_upstream= _sg_detached=0 _sg_ahead=0 _sg_behind=0 _sg_mod=0 _sg_new=0 _sg_conf=0 _sg_ins=0 _sg_del=0
  [[ -n $_shade_top ]] || return
  local out line oid
  local -a ab
  out=$(git status --porcelain=v2 --branch 2>/dev/null) || return
  for line in ${(f)out}; do
    case $line in
      ('# branch.head '*)     _sg_branch=${line#'# branch.head '} ;;
      ('# branch.oid '*)      oid=${line#'# branch.oid '} ;;
      ('# branch.upstream '*) _sg_upstream=${line#'# branch.upstream '} ;;
      ('# branch.ab '*)       ab=(${=${line#'# branch.ab '}}); _sg_ahead=${ab[1]#+}; _sg_behind=${ab[2]#-} ;;
      ('? '*)                 (( _sg_new++ )) ;;
      ([12]' '*)              if [[ ${line[3,4]} == A? ]]; then (( _sg_new++ )); else (( _sg_mod++ )); fi ;;
      ('u '*)                 (( _sg_conf++ )) ;;
    esac
  done
  [[ $_sg_branch == '(detached)' ]] && _sg_branch=${oid[1,7]} _sg_detached=1
  if (( _sg_mod + _sg_new + _sg_conf )); then
    local s; s=$(git diff --shortstat HEAD 2>/dev/null)
    [[ $s =~ '([0-9]+) insertion' ]] && _sg_ins=$match[1]
    [[ $s =~ '([0-9]+) deletion' ]]  && _sg_del=$match[1]
  fi
}

# rebase / merge / … in progress: read from the git dir, no git call
_shade_git_op() {
  _sg_op= _sg_step=
  local g=$_shade_gitdir
  [[ -n $g ]] || return
  if [[ -d $g/rebase-merge ]]; then
    _sg_op=rebase
    [[ -r $g/rebase-merge/msgnum ]] && _sg_step="$(<$g/rebase-merge/msgnum)/$(<$g/rebase-merge/end)"
    [[ -r $g/rebase-merge/head-name ]] && _sg_branch=${"$(<$g/rebase-merge/head-name)"#refs/heads/} _sg_detached=0   # the branch being rebased
  elif [[ -d $g/rebase-apply ]]; then
    if [[ -e $g/rebase-apply/applying ]]; then _sg_op=am; else _sg_op=rebase; fi
    [[ -r $g/rebase-apply/next ]] && _sg_step="$(<$g/rebase-apply/next)/$(<$g/rebase-apply/last)"
    [[ -r $g/rebase-apply/head-name ]] && _sg_branch=${"$(<$g/rebase-apply/head-name)"#refs/heads/} _sg_detached=0
  elif [[ -e $g/MERGE_HEAD ]];       then _sg_op=merge
  elif [[ -e $g/CHERRY_PICK_HEAD ]]; then _sg_op=cherry-pick
  elif [[ -e $g/REVERT_HEAD ]];      then _sg_op=revert
  elif [[ -e $g/BISECT_LOG ]];       then _sg_op=bisect
  fi
}

_shade_is_github() {
  [[ -n $_shade_gitdir ]] || return 1
  local cfg=$_shade_gitdir/config
  [[ $_shade_gitdir == */worktrees/* ]] && cfg=${_shade_gitdir%/worktrees/*}/config
  [[ -r $cfg && "$(<$cfg)" == *github.com* ]]
}

# a repo keeps its colour: picked from the bright palette by its name
_shade_repo_colour() {
  local -a cols=(12 5 4 13 9 3)
  local -i h=0
  local c
  for c in ${(s::)1}; do (( h = (h * 31 + #c) % 1000003 )); done
  REPLY=${cols[h % ${#cols} + 1]}
}

# the repo's chip / live-rail colour: its palette colour, softened toward the background
_shade_chip_colour() {
  _shade_repo_colour $1
  _shade_mix $_sc[$REPLY] $_sc[bg] 84
}

# ---------------------------------------------------------------- pull request (gh, in the background)

typeset -gA _shade_pr
typeset -gi _shade_gh_fd=0
typeset -g  _shade_gh_file= _shade_pr_file=
typeset -g  _shade_pr_jq='[.number, .state,
  ([.statusCheckRollup[]? | (.conclusion // .state // "")] as $s
   | ($s | map(select(. == "SUCCESS" or . == "NEUTRAL" or . == "SKIPPED")) | length),
     ($s | map(select(. == "FAILURE" or . == "ERROR" or . == "CANCELLED" or . == "TIMED_OUT" or . == "ACTION_REQUIRED" or . == "STARTUP_FAILURE")) | length),
     ($s | length)),
  (.reviewRequests | length), .title] | @tsv'

# cache line: epoch \t number \t state \t passed \t failed \t total \t reviews \t title   (or epoch \t none)
_shade_pr_load() {
  _shade_pr=()
  REPLY=-1
  [[ -n $1 && -r $1 ]] || return
  local -a v=("${(@ps:\t:)$(<$1)}")
  REPLY=$(( EPOCHSECONDS - ${v[1]:-0} ))
  [[ -z $v[2] || $v[2] == none ]] && return
  _shade_pr=(num $v[2] state $v[3] pass $v[4] fail $v[5] total $v[6] reviews $v[7] title "$v[8]")
}

_shade_pr_pending() { (( ${+_shade_pr[num]} && _shade_pr[state] == OPEN && _shade_pr[pass] + _shade_pr[fail] < _shade_pr[total] )) }

# $1 = force: fetch even if the cache is fresh
_shade_pr_update() {
  _shade_pr_file=
  _shade_pr=()
  [[ -n $_shade_top && -n $_sg_branch ]] && (( ! _sg_detached )) || return
  _shade_is_github || return
  local key="$_shade_top@$_sg_branch"
  _shade_pr_file=$_shade_cache/pr-${key//[^A-Za-z0-9._-]/_}
  _shade_pr_load $_shade_pr_file
  local -i age=$REPLY max=90
  if (( ! ${+_shade_pr[num]} )); then max=300; fi
  _shade_pr_pending && max=15
  (( age >= 0 && age < max )) && [[ $1 != force ]] && return
  (( _shade_gh_fd )) && return                # one fetch at a time
  (( $+commands[gh] )) || return
  _shade_gh_file=$_shade_pr_file
  exec {_shade_gh_fd}< <(
    builtin cd -q -- $_shade_top 2>/dev/null || exit
    local r; r=$(gh pr view "$_sg_branch" --json number,state,title,statusCheckRollup,reviewRequests --jq "$_shade_pr_jq" 2>/dev/null)
    print -r -- "$EPOCHSECONDS"$'\t'"${r:-none}"
  )
  zle -F $_shade_gh_fd _shade_gh_done
}

_shade_gh_done() {
  local fd=$1 line=
  IFS= read -r -u $fd line
  zle -F $fd
  exec {fd}<&-
  _shade_gh_fd=0
  [[ -n $line && -n $_shade_gh_file ]] && print -r -- $line >| $_shade_gh_file
  _shade_info_right
  _shade_build 1
  zle && zle reset-prompt
}

# while checks run, look again every 15 s at the prompt so the chip moves on its own
TRAPALRM() {
  [[ -n $_shade_pr_file ]] || return
  _shade_pr_update force
}

# chip: ✓ PR #14 · 3/3   ($1 non-empty: include the title)
_shade_pr_chip() {
  REPLY=
  (( ${+_shade_pr[num]} )) || return
  local -i p=$_shade_pr[pass] f=$_shade_pr[fail] t=$_shade_pr[total]
  local ic c tint cnt= title=
  (( t )) && cnt=" · $p/$t"
  case $_shade_pr[state] in
    (MERGED) ic=$_si[merge] c=13 tint=$_sc[t13] cnt=' · merged' ;;
    (CLOSED) ic=$_si[x] c=8  tint=$_sc[border] cnt=' · closed' ;;
    (*) if   (( f ));    then ic=$_si[x]     c=1 tint=$_sc[t1]
        elif (( p < t )); then ic=$_si[clock] c=3 tint=$_sc[t3]
        else                   ic=$_si[check] c=5 tint=$_sc[t5]
        fi ;;
  esac
  if [[ -n $1 ]]; then
    title=$_shade_pr[title]
    (( $#title > 32 )) && title="${title[1,31]}…"
    title=" ${title//\%/%%}"
  fi
  _shade_chip $tint $c "$ic PR #$_shade_pr[num]$title$cnt"
}

# ---------------------------------------------------------------- the block

typeset -g  _shade_fix=   # did-you-mean suggestion; tab on an empty line takes it
typeset -g  _shade_bline _shade_prchip   # second header line in a repo: branch, bar, chips
typeset -g  _shade_ctx _shade_rpre _shade_res _shade_time _shade_l1 _shade_l2 _shade_panel _shade_cmd
typeset -g  _shade_live='#e2d059' _shade_live_f=11
typeset -gi _shade_bid=0 _shade_bn=0 _shade_ran=0 _shade_first=1 _shade_skip_gap=0
typeset -gF _shade_start=0

_shade_preexec() {
  _shade_start=$EPOCHREALTIME
  _shade_ran=1
  _shade_cmd=$1
  _shade_fix=
  [[ $1 == (clear|reset)(| *) ]] && _shade_skip_gap=1   # no blank line on top of a cleared screen
}

# 4.2s · 2m 14s · 1h 3m
_shade_dur() {
  local -i s=$1
  if   (( $1 < 60 ));  then printf '%.1fs' $1
  elif (( s < 3600 )); then printf '%dm %ds' $(( s / 60 )) $(( s % 60 ))
  else                      printf '%dh %dm' $(( s / 3600 )) $(( s % 3600 / 60 ))
  fi
}

# path as breadcrumbs, the repo root as a chip:   ~ › Projects › [ thesis ] › tracers › kernels
_shade_crumbs() {
  local sep="%F{8} › %f" p out=
  local -a pre sub
  if [[ -n $_shade_top ]] && _shade_rel $PWD; then
    local rel=$REPLY
    local ltop=${PWD%"$rel"}            # the repo root as this shell spells it (through symlinks)
    local base=${(D)ltop:h} name=${ltop:t}
    [[ $base == / ]] && pre=() || pre=(${(s:/:)base})
    (( $#pre > 2 )) && pre=('…' $pre[-2,-1])
    sub=(${(s:/:)rel})
    (( $#sub > 3 )) && sub=('…' $sub[-2,-1])
    for p in $pre; do out+="%F{$_sc[mute]}${p//\%/%%}%f$sep"; done
    _shade_chip_colour ${_shade_top:t}
    _shade_chip $REPLY 0 "$_si[folder] ${name//\%/%%}"
    out+=$REPLY
    local -i i
    for (( i = 1; i <= $#sub; i++ )); do
      if (( i == $#sub )); then out+="$sep%F{12}${sub[i]//\%/%%}%f"
      else                      out+="$sep%F{5}${sub[i]//\%/%%}%f"
      fi
    done
  else
    pre=(${(s:/:)${(D)PWD}})
    [[ $PWD == / ]] && pre=(/)
    (( $#pre > 4 )) && pre=('…' $pre[-3,-1])
    local -i i
    for (( i = 1; i <= $#pre; i++ )); do
      if (( i == $#pre )); then out+="%F{15}${pre[i]//\%/%%}%f"
      else                      out+="%F{$_sc[mute]}${pre[i]//\%/%%}%f$sep"
      fi
    done
  fi
  REPLY=$out
}

# branch ↑ahead ↓behind, then a 1–4 cell bar of lines added (green) against removed (red), or ✓ clean
_shade_branch_seg() {
  REPLY=
  [[ -n $_sg_branch ]] || return
  local out="  %F{12}$_si[branch] ${_sg_branch//\%/%%}%f"
  (( _sg_ahead ))  && out+=" %F{5}↑$_sg_ahead%f"
  (( _sg_behind )) && out+=" %F{1}↓$_sg_behind%f"
  local -i t=$(( _sg_ins + _sg_del )) n ni
  if (( t )); then
    if   (( t <= 10 ));  then n=1
    elif (( t <= 50 ));  then n=2
    elif (( t <= 200 )); then n=3
    else                      n=4
    fi
    # each cell is coloured by where it sits against the share of added lines: green → amber → red
    local -i i w
    out+='  '
    for (( i = 0; i < n; i++ )); do
      w=$(( 50 + (100 * _sg_ins / t - (200 * i + 100) / (2 * n)) * 2 ))
      (( w > 100 )) && w=100; (( w < 0 )) && w=0
      if   (( w >= 50 )); then _shade_mix $_sc[5] $_sc[3] $(( (w - 50) * 2 ))
      else                     _shade_mix $_sc[3] $_sc[1] $(( w * 2 ))
      fi
      _shade_cell_p $REPLY; out+=$REPLY
    done
  elif (( _sg_new ));         then _shade_cell_p $_sc[5]; out+="  $REPLY"
  elif (( _sg_mod + _sg_conf )); then _shade_cell_p $_sc[3]; out+="  $REPLY"
  else                             out+="  %F{8}$_si[check] clean%f"
  fi
  REPLY=$out
}

typeset -gA _shade_op_label=(rebase rebasing am applying merge merging cherry-pick cherry-picking revert reverting bisect bisecting)

# left side: crumbs, branch, operation chip, env, jobs, nesting; and the live rail colour
_shade_info_left() {
  _shade_crumbs; local ctx=$REPLY
  _shade_branch_seg; local bl=${REPLY#  }
  if [[ -n $_sg_op ]]; then
    _shade_chip $_sc[warn] 0 "$_si[warn] $_shade_op_label[$_sg_op]${_sg_step:+ $_sg_step}"
    bl+="  $REPLY"
  fi
  _shade_bline=$bl

  local env=
  if [[ -n $VIRTUAL_ENV && ${VIRTUAL_ENV:t} != .venv ]]; then env=${VIRTUAL_ENV:t}   # the default ~/.venv is always on
  elif [[ -n $CONDA_DEFAULT_ENV && $CONDA_DEFAULT_ENV != base ]]; then env=${CONDA_DEFAULT_ENV:t}
  fi
  [[ -n $env ]] && ctx+="  %F{9}$_si[env] ${env//\%/%%}%f"
  ctx+="%(1j.  %F{8}$_si[jobs] %j%f.)"
  (( SHLVL > 1 )) && ctx+="  %F{8}L$SHLVL%f"
  _shade_ctx=$ctx

  if [[ -n $_sg_op ]]; then
    _shade_live=$_sc[warn] _shade_live_f=$_sc[warn]
  elif [[ -n $_shade_top ]]; then
    _shade_chip_colour ${_shade_top:t}; _shade_live=$REPLY _shade_live_f=$REPLY
  else
    _shade_live=$_sc[11] _shade_live_f=11
  fi
}

# right side before the clock: ↩ where cd - goes (inside the repo), the PR chip
_shade_info_right() {
  local r=
  if [[ -n $OLDPWD && $OLDPWD != $PWD ]] && _shade_rel $OLDPWD; then
    r+="%F{8}$_si[back] ${${OLDPWD:t}//\%/%%}/%f   "
  fi
  _shade_pr_load $_shade_pr_file
  _shade_pr_chip; _shade_prchip=$REPLY
  _shade_rpre=$r
  if _shade_pr_pending; then TMOUT=15; else TMOUT=0; fi
}

# the conflict panel under the input line, while a rebase / merge / cherry-pick stops
_shade_info_panel() {
  _shade_panel=
  [[ -n $_sg_op && $_sg_op != bisect ]] || return
  (( $+functions[_shade_conflict_rows] )) || return
  local -a rows
  _shade_conflict_rows; rows=("${reply[@]}")
  (( $#rows )) || return
  local -i W=$(( COLUMNS - 8 > 110 ? 110 : COLUMNS - 8 ))
  _shade_box $_sc[wborder] $W "${rows[@]}"
  local line out= rail
  _shade_rail_raw; rail=$REPLY
  for line in "${reply[@]}"; do out+=$'\r\n'"$rail ${(%)line}"; done
  out+=$'\e['$#reply$'A\e[5G'   # back up to the input line, just after "❯ "
  _shade_panel=${out//\%/%%}
}

_shade_info() {
  _shade_git_status
  _shade_git_op
  _shade_info_left
  _shade_pr_update
  _shade_info_right
  _shade_info_panel
}

# $1: 1 = the prompt being typed at, 0 = a block already sent
_shade_build() {
  local rail clock char
  _shade_rail_p $_shade_bid $(( $1 ? 11 : 8 )); rail=$REPLY
  if (( $1 )); then clock="%F{12}$_shade_time%f" char="%(!.%F{1}#.%F{$_shade_live_f}❯)%f"
  else              clock="%F{8}$_shade_time%f"  char='%(!.%F{1}#.%F{8}❯)%f'
  fi

  local right="$_shade_rpre$clock$_shade_res"
  local zero='%([BSUbfksu]|([FK]|){*}|\{*%\})'
  local -i lw=$(( ${#${(S%%)_shade_ctx//$~zero/}} + 2 )) rw=${#${(S%%)right//$~zero/}}
  local -i pad=$(( COLUMNS - lw - rw - 1 ))
  if (( pad < 2 )); then          # narrow window: shed the right side, clock last
    right="$clock$_shade_res"; rw=${#${(S%%)right//$~zero/}}; pad=$(( COLUMNS - lw - rw - 1 ))
    (( pad < 2 )) && right= pad=0
  fi

  _shade_l1="$rail $_shade_ctx${(l:pad:)}$right"
  if [[ -n $_shade_bline ]]; then
    _shade_l1+=$'\n'"$rail $_shade_bline${_shade_prchip:+   $_shade_prchip}"
  fi
  _shade_l2="$rail $char "
  (( $1 )) && [[ -n $_shade_panel ]] && _shade_l2+="%{$_shade_panel%}"
}

_shade_precmd() {
  local -i st=$?
  (( $+functions[_shade_box_end] )) && _shade_box_end
  _shade_palette

  # how the block that just ran ended: colour its rail, note time and status
  _shade_res=
  local hex=$_sc[idle]
  if (( _shade_ran )); then
    local -F d=$(( EPOCHREALTIME - _shade_start ))
    (( d >= 2 )) && _shade_res+="   %F{7}$(_shade_dur $d)%f"
    if (( st == 0 )); then _shade_res+="  %F{5}$_si[check]%f "; hex=$_sc[ok]
    else                   _shade_res+="  %F{1}$_si[x] $st%f"; hex=$_sc[fail]
    fi
  fi
  _shade_paint $_shade_bid $hex

  if [[ -e $_shade_cache/fix-$$ ]]; then
    _shade_fix=$(<$_shade_cache/fix-$$)
    rm -f -- $_shade_cache/fix-$$
  fi

  if (( _shade_first )); then
    _shade_scan
  elif (( _shade_ran )); then
    [[ $_shade_cmd == (git|gh|yadm)(| *) ]] && _shade_scan
    (( $+functions[_shade_after] )) && _shade_after $st "$_shade_cmd"   # printed inside the finished block
  fi
  _shade_ran=0

  # one blank line between blocks
  if (( _shade_first || _shade_skip_gap )); then _shade_first=0 _shade_skip_gap=0
  else print
  fi

  _shade_newblock
  _shade_cellpx
  _shade_info
  _shade_paint $_shade_bid $_shade_live
  strftime -s _shade_time %H:%M $EPOCHSECONDS
  _shade_build 1
}

_shade_newblock() {
  (( _shade_bn = _shade_bn % 16383 + 1 ))
  _shade_bid=$(( (($$ & 511) << 14) | _shade_bn ))
}

# after cd from a widget (ctrl-t jump): same block, new place
_shade_refresh() {
  _shade_info
  _shade_paint $_shade_bid $_shade_live
  _shade_build 1
}

_shade_chpwd() {
  local old=$_shade_top
  _shade_scan
  (( $+functions[_shade_cd_note] )) && _shade_cd_note $old
}

# dim the block when it is sent (or abandoned with ^C, $1 = trap); its clock becomes the time it ran
_shade_finish() {
  strftime -s _shade_time %H:%M $EPOCHSECONDS
  local had_panel=$_shade_panel
  _shade_build 0
  zle reset-prompt
  # a hook that fails stops the hooks after it (kitty's, highlighting, box routing): always succeed
  [[ -n $had_panel ]] || return 0
  # wipe the panel drawn under the input line
  if [[ $1 == trap ]]; then           # CURSOR is read-only in a trap: clear from the next line down
    zle -R
    print -rn -- $'\e[1B\e[1G\e[J\e[1A' >$TTY
  else
    CURSOR=$#BUFFER
    zle -R
    print -rn -- $'\e[J' >$TTY
  fi
}
add-zle-hook-widget line-finish _shade_finish

# ^C at the prompt closes the block like an empty enter: grey rail, then a fresh block
TRAPINT() {
  if zle; then
    _shade_finish trap
    _shade_paint $_shade_bid $_sc[idle]
    _shade_res=
    _shade_newblock
    _shade_paint $_shade_bid $_shade_live
    strftime -s _shade_time %H:%M $EPOCHSECONDS
    _shade_build 1
    _shade_l1=$'\n'$_shade_l1        # the blank line precmd would print
  fi
  return $(( 128 + $1 ))
}

TRAPWINCH() {
  zle || return
  _shade_info_panel
  _shade_build 1
  zle reset-prompt
}

add-zsh-hook preexec _shade_preexec
add-zsh-hook chpwd _shade_chpwd
# first, so $? is still the command's status
precmd_functions=(_shade_precmd ${precmd_functions:#_shade_precmd})

PROMPT='${_shade_l1}
${_shade_l2}'
RPROMPT=''

source $SHADE_DIR/blocks.zsh
source $SHADE_DIR/keys.zsh
