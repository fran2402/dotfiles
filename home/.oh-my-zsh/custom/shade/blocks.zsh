# shade blocks: what shade prints inside a block, under the rail.
#   entering a repo   → repo card (who, branch vs origin, PR, last commit, what changed where)
#   moving inside one → one line: where you are and where cd - goes
#   leaving one       → one line
#   git push          → PR card with the checks
#   bare ls           → listing with git marks and sizes (ls with arguments is eza)
# Sourced by the shade theme; uses its palette (_sc), icons (_si), rail and git state.

# ---------------------------------------------------------------- helpers

# display width of a prompt-escaped string
_shade_w() {
  local zero='%([BSUbfksu]|([FK]|){*}|\{*%\})'
  REPLY=${#${(S%%)1//$~zero/}}
}

# $1 plain text, $2 max width → REPLY, cut with … and %-escaped
_shade_cut() {
  local s=$1
  (( $#s > $2 )) && s="${s[1,$2-1]}…"
  REPLY=${s//\%/%%}
}

# $1 seconds → "just now", "12 min ago", "2 h ago", "3 d ago"
_shade_ago() {
  local -i s=$1
  if   (( s < 60 ));    then REPLY='just now'
  elif (( s < 3600 ));  then REPLY="$(( s / 60 )) min ago"
  elif (( s < 86400 )); then REPLY="$(( s / 3600 )) h ago"
  else                       REPLY="$(( s / 86400 )) d ago"
  fi
}

# $1 ISO-8601 UTC time → REPLY epoch (0 if empty)
_shade_epoch() {
  REPLY=0
  [[ -n $1 && $1 != 0001-* ]] || return
  local TZ=UTC
  strftime -r -s REPLY '%Y-%m-%dT%H:%M:%SZ' $1 2>/dev/null || REPLY=0
}

# $1 bytes → "4.1 KB"
_shade_size() {
  local -i b=$1
  if   (( b < 1024 ));    then REPLY="$b B"
  elif (( b < 1048576 )); then REPLY=$(printf '%.1f KB' $(( b / 1024.0 )))
  elif (( b < 1073741824 )); then REPLY=$(printf '%.1f MB' $(( b / 1048576.0 )))
  else                         REPLY=$(printf '%.1f GB' $(( b / 1073741824.0 )))
  fi
}

# a cell of width $3: $1 on the left, $2 flush right
_shade_cell() {
  _shade_w $1; local -i lw=$REPLY
  _shade_w $2; local -i rw=$REPLY
  local -i pad=$(( $3 - lw - rw ))
  (( pad < (rw ? 1 : 0) )) && pad=$(( rw ? 1 : 0 ))
  REPLY="$1${(l:pad:)}$2"
}

# _shade_box <border colour> <inner width> row… → reply=(lines)
# a row is "left" or "left<US>right" (US = \x1f), prompt-escaped; right is pushed flush right
_shade_box() {
  local bc=$1 row l r
  local -i W=$2 lw rw pad
  shift 2
  reply=("%F{$bc}╭${(pl:W+2::─:)}╮%f")
  for row in "$@"; do
    l=${row%%$'\x1f'*} r=
    [[ $row == *$'\x1f'* ]] && r=${row#*$'\x1f'}
    _shade_w $l; lw=$REPLY
    _shade_w $r; rw=$REPLY
    pad=$(( W - lw - rw ))
    if (( rw && pad < 2 )); then r= rw=0 pad=$(( W - lw )); fi
    (( pad < 0 )) && pad=0
    reply+=("%F{$bc}│%f $l${(l:pad:)}$r %F{$bc}│%f")
  done
  reply+=("%F{$bc}╰${(pl:W+2::─:)}╯%f")
}

_shade_box_width() { REPLY=$(( COLUMNS - 8 > 110 ? 110 : COLUMNS - 8 )) }

# git status of the repo as marks: reply assoc path → M / A / ? / D / U   (paths from the repo root)
_shade_marks() {
  typeset -gA _shade_mark=()
  local line x
  for line in ${(f)"$(git -C $_shade_top status --porcelain=v1 -uall --no-renames 2>/dev/null)"}; do
    x=${line[1,2]}
    case $x in
      ('??')         _shade_mark[${line[4,-1]}]='?' ;;
      (U?|?U|AA|DD)  _shade_mark[${line[4,-1]}]=U ;;
      (A?)           _shade_mark[${line[4,-1]}]=A ;;
      (?D|D?)        _shade_mark[${line[4,-1]}]=D ;;
      (*)            _shade_mark[${line[4,-1]}]=M ;;
    esac
  done
}

typeset -gA _shade_mark_col=(M 3 A 5 '?' 13 D 1 U 1)
_shade_markstr() { [[ -n $1 ]] && print -rn -- "%F{$_shade_mark_col[$1]}$1%f" }

# ---------------------------------------------------------------- cd notes and the repo card

# $1 = repo root before the cd
_shade_cd_note() {
  (( _shade_ran && ZSH_SUBSHELL == 0 )) || return   # only for a command typed at the prompt
  zle && return                                     # widgets redraw the prompt themselves
  local old=$1
  if [[ -n $_shade_top && $_shade_top != $old ]]; then
    _shade_card_repo
  elif [[ -n $old && -z $_shade_top ]]; then
    _shade_say "%F{8}left%f %F{7}${${old:t}//\%/%%}%f"
  elif [[ -n $_shade_top && $PWD != $OLDPWD ]]; then
    local name=${_shade_top:t}
    local out="%F{8}moved%f %F{7}${name//\%/%%}/%f"
    _shade_rel $PWD
    local -a sub=(${(s:/:)REPLY})
    local -i i
    for (( i = 1; i <= $#sub; i++ )); do
      out+=" %F{8}→%f %F{$(( i == $#sub ? 11 : 5 ))}${sub[i]//\%/%%}/%f"
    done
    if (( $#sub == 1 )); then out+="   %F{8}1 level into the repo%f"
    elif (( $#sub )); then out+="   %F{8}$#sub levels into the repo%f"
    else                 out+="   %F{8}at the repo root%f"
    fi
    local back=${OLDPWD:t}
    _shade_rel $OLDPWD && out+="  %F{8}·%f  %F{12}cd -%f %F{8}back to%f %F{7}${back//\%/%%}/%f"
    _shade_say $out
  fi
}

_shade_card_repo() {
  local top=$_shade_top name=${_shade_top:t}
  _shade_git_status
  _shade_git_op
  _shade_pr_update
  local info=$_shade_cache/repo-${top//[^A-Za-z0-9._-]/_}
  local full= vis= lang= issues=

  if [[ -r $info ]]; then
    local -a v=("${(@ps:\t:)$(<$info)}")
    full=$v[1] vis=${(L)v[2]} lang=${(L)v[3]} issues=$v[4]
  fi
  if [[ -z $full ]]; then
    local url=$(git -C $top config --get remote.origin.url 2>/dev/null)
    if [[ -n $url ]]; then
      local -a parts=(${(s:/:)${${url%.git}##*:}})
      full=${(j:/:)parts[-2,-1]}
    else
      full=$name
    fi
  fi
  # refresh what only GitHub knows, for next time
  if _shade_is_github && (( $+commands[gh] )); then
    ( builtin cd -q -- $top && gh repo view --json nameWithOwner,visibility,primaryLanguage,issues \
        --jq '[.nameWithOwner, .visibility, (.primaryLanguage.name // ""), .issues.totalCount] | @tsv' \
        >| $info.tmp 2>/dev/null && [[ -s $info.tmp ]] && mv -f $info.tmp $info ) &!
  fi

  local -i W; _shade_box_width; W=$REPLY
  local -a rows
  _shade_chip_colour $name
  local -a metas=($vis $lang)
  local meta=${(j: · :)metas}
  local first="%F{$REPLY}$_si[folder]%f %F{15}${full//\%/%%}%f"
  [[ -n $meta ]] && first+="  %F{8}$meta%f"
  rows+=("$first"$'\x1f'"%F{8}entered repo%f")

  # branch against origin, PR, reviews
  if [[ -n $_sg_branch ]]; then
    local b="%F{12}$_si[branch] ${_sg_branch//\%/%%}%f"
    [[ -n $_sg_upstream ]] && b+="  %F{7}$_sg_ahead ahead, $_sg_behind behind ${_sg_upstream%%/*}%f"
    _shade_pr_load $_shade_pr_file
    local chip rev=
    _shade_pr_chip title; chip=$REPLY
    _shade_w "$b   $chip"; (( REPLY > W )) && { _shade_pr_chip; chip=$REPLY }   # no room for the title
    [[ -n $chip ]] && b+="   $chip"
    if (( ${_shade_pr[reviews]:-0} )); then
      rev="%K{$_sc[t1]}%F{1} $_si[user] $_shade_pr[reviews] review${${_shade_pr[reviews]:#1}:+s} requested %k%f"
      _shade_w "$b  $rev"; (( REPLY <= W )) && b+="  $rev"
    fi
    rows+=("$b")
  fi

  local -a last=("${(@ps:\x1f:)$(git -C $top log -1 --format='%h%x1f%s%x1f%cr' 2>/dev/null)}")
  if [[ -n $last[1] ]]; then
    _shade_cut "$last[2]" $(( W - 22 - $#last[3] > 8 ? W - 22 - $#last[3] : 8 ))
    rows+=("%F{8}$_si[last] last%f  %F{3}$last[1]%f  %F{7}$REPLY%f  %F{8}· $last[3]%f")
  fi
  rows+=("")

  # what is where: directories (opened when something inside changed) | files
  _shade_marks
  local -a dirs=($top/*(N/:t)) files=($top/*(N^/:t)) left right kids
  local -i cw=$(( (W - 3) / 2 )) i j nnew nchg
  local d k m p conn annot
  for (( i = 1; i <= $#dirs; i++ )); do
    d=$dirs[i]
    conn=$(( i == $#dirs ? 1 : 0 ))
    nnew=0 nchg=0
    for p m in ${(kv)_shade_mark}; do
      [[ $p == $d/* ]] || continue
      if [[ $m == (A|\?) ]]; then (( nnew++ )); else (( nchg++ )); fi
    done
    annot=
    (( nnew )) && annot+="%F{1}$nnew new%f"
    (( nchg )) && annot+="${annot:+ }%F{3}$nchg changed%f"
    _shade_cut "$d/" $(( cw - 14 ))
    _shade_cell "%F{8}${${conn:#1}:+├}${${conn:#0}:+└}%f %F{5}$REPLY%f" "$annot" $cw
    left+=("$REPLY")
    if (( nnew + nchg )); then
      kids=($top/$d/*(N:t))
      (( $#kids > 6 )) && kids=($kids[1,5])
      for (( j = 1; j <= $#kids; j++ )); do
        k=$kids[j] m=${_shade_mark[$d/$k]}
        [[ -d $top/$d/$k ]] && k+=/
        _shade_cut "$k" $(( cw - 10 ))
        _shade_cell "%F{8}${${conn:#1}:+│}${${conn:#0}:+ } ${${${j:#$#kids}:+├}:-└}%f %F{7}$REPLY%f" "$(_shade_markstr $m)" $cw
        left+=("$REPLY")
      done
    fi
    (( $#left >= 14 )) && { left+=("%F{8}  … $(( $#dirs - i )) more%f"); break }
  done
  for (( i = 1; i <= $#files; i++ )); do
    k=$files[i] m=${_shade_mark[$k]}
    _shade_cut "$k" $(( cw - 6 ))
    _shade_cell "%F{8}${${${i:#$#files}:+├}:-└}%f %F{12}$REPLY%f" "$(_shade_markstr $m)" $cw
    right+=("$REPLY")
    (( $#right >= 12 )) && { right+=("%F{8}  … $(( $#files - i )) more%f"); break }
  done

  local -a foot
  local -i stash=$(git -C $top rev-list --walk-reflogs --count refs/stash 2>/dev/null)
  (( stash )) && foot+=("stash $stash")
  [[ -n $issues ]] && foot+=("issues $issues open")
  local todo=$(timeout 0.3 git -C $top grep -I -c -w -E 'TODO|FIXME' 2>/dev/null)
  local -i ntodo=0
  for p in ${(f)todo}; do (( ntodo += ${p##*:} )); done
  (( ntodo )) && foot+=("TODO $ntodo")
  (( $#foot )) && right+=("%F{8}${(j:  ·  :)foot}%f")

  local -i n=$(( $#left > $#right ? $#left : $#right ))
  for (( i = 1; i <= n; i++ )); do
    _shade_cell "${left[i]}" "" $cw
    rows+=("$REPLY   ${right[i]}")
  done

  _shade_box $_sc[border] $W "${rows[@]}"
  _shade_say "${reply[@]}"
}

# ---------------------------------------------------------------- after a command

# $1 exit status, $2 the command line
_shade_after() {
  (( $1 == 0 )) || return
  [[ $2 == git\ push(| *) ]] && _shade_card_pr
}

typeset -g _shade_prcard_jq='(["h", .number, .title, .state, .updatedAt] | @tsv),
  (.statusCheckRollup[]? | ["c", (.name // .context // "check"), (.status // ""), (.conclusion // .state // ""),
                            (.startedAt // .createdAt // ""), (.completedAt // "")] | @tsv),
  (.reviewRequests[]? | ["r", (.login // .name // .slug // "?")] | @tsv)'

# the pull request of this branch with its checks, right after a push
_shade_card_pr() {
  [[ -n $_shade_top ]] && _shade_is_github && (( $+commands[gh] )) || return
  local out
  out=$(timeout 6 gh pr view --json number,title,state,updatedAt,statusCheckRollup,reviewRequests --jq "$_shade_prcard_jq" 2>/dev/null) || return
  [[ -n $out ]] || return

  local -a h checks reviewers v
  local line
  for line in ${(f)out}; do
    v=("${(@ps:\t:)line}")
    case $v[1] in
      (h) h=("${v[@]:1}") ;;
      (c) checks+=("$line") ;;
      (r) reviewers+=("$v[2]") ;;
    esac
  done
  [[ -n $h[1] ]] || return

  local -i W; _shade_box_width; W=$REPLY
  local -i pass=0 fail=0 total=$#checks started ended now=$EPOCHSECONDS
  local cs= icon dur state
  for line in $checks; do
    v=("${(@ps:\t:)line}")
    state=$v[4]
    _shade_epoch $v[5]; started=$REPLY
    _shade_epoch $v[6]; ended=$REPLY
    case $state in
      (SUCCESS|NEUTRAL|SKIPPED) icon="%F{5}$_si[check]%f"; (( pass++ )) ;;
      (FAILURE|ERROR|CANCELLED|TIMED_OUT|ACTION_REQUIRED|STARTUP_FAILURE) icon="%F{1}$_si[x]%f"; (( fail++ )) ;;
      (*) if (( started )); then icon="%F{3}$_si[clock]%f"; else icon="%F{8}$_si[queue]%f"; fi ;;
    esac
    if   (( started && ended )); then dur=$(_shade_dur $(( ended - started )))
    elif (( started ));          then dur=$(_shade_dur $(( now - started )))
    else                              dur=queued
    fi
    [[ $dur == <->.<->s ]] && dur="${dur%%.*}s"
    _shade_cut "$v[2]" 24
    local piece="$icon %F{7}$REPLY%f %F{8}$dur%f"
    _shade_w "$cs$piece"
    (( REPLY + 4 > W )) && break
    cs+="${cs:+    }$piece"
  done

  # keep the prompt chip in step with what we just saw
  if [[ -n $_shade_pr_file ]]; then
    print -r -- "$now"$'\t'"$h[1]"$'\t'"$h[3]"$'\t'"$pass"$'\t'"$fail"$'\t'"$total"$'\t'"$#reviewers"$'\t'"$h[2]" >| $_shade_pr_file
  fi

  _shade_cut "$h[2]" $(( W / 2 )); local title=$REPLY
  _shade_epoch $h[4]; _shade_ago $(( now - REPLY ))
  local watch=
  if (( total )); then
    watch="%F{8}all checks done%f"
    (( pass + fail < total )) && watch="%F{8}watching CI%f"
  fi
  local -a rows=("%F{5}$_si[pr]%f %F{15}PR #$h[1]%f  %F{7}$title%f  %F{8}· ${(L)h[3]} · updated $REPLY%f"$'\x1f'"$watch")
  if (( total )); then
    rows+=("$cs")
    local -i fill=$(( (pass + fail) * W / total ))
    local bc=3; (( pass + fail == total )) && bc=5; (( fail )) && bc=1
    rows+=("%F{$bc}${(pl:fill::━:)}%F{8}${(pl:W-fill::─:)}%f")
  fi
  local tail="%F{12}gh pr view --web%f %F{8}to open%f"
  if (( $#reviewers )); then
    rows+=("%F{8}$_si[user] review requested from%f %F{13}${(j:, :)${reviewers//\%/%%}}%f  %F{8}·%f  $tail")
  else
    rows+=("$tail")
  fi

  _shade_box $_sc[border] $W "${rows[@]}"
  _shade_say "${reply[@]}"
}

# ---------------------------------------------------------------- ls

_shade_ls() {
  local -a dirs=(*(Nn/)) files=(*(Nn^/)) all
  all=($dirs $files)
  if (( ! $#all )); then _shade_say "%F{8}empty%f"; return; fi
  if (( $#all > LINES - 10 || $#all > 40 )); then _shade_ls_grid; return; fi

  local rel=
  typeset -gA _shade_mark=()
  if [[ -n $_shade_top ]]; then
    _shade_marks
    _shade_rel $PWD; rel=${REPLY#/}; [[ -n $rel ]] && rel+=/
  fi
  local -i W i n
  _shade_box_width; W=$REPLY
  local e name m right p col
  local -a st lines
  for (( i = 1; i <= $#all; i++ )); do
    e=$all[i] m= right=
    if [[ -d $e ]]; then
      name="%F{5}${e//\%/%%}/%f"
      local -a inner=($e/*(DN))
      for p in ${(k)_shade_mark}; do [[ $p == $rel$e/* ]] && { m=M; break }; done
      if (( $#inner == 1 )); then right="%F{8}1 item%f"; else right="%F{8}$#inner items%f"; fi
    else
      col=15
      [[ -L $e ]] && col=6
      [[ -x $e && ! -L $e ]] && col=2
      name="%F{$col}${e//\%/%%}%f"
      m=${_shade_mark[$rel$e]}
      zstat -L -A st +size -- $e 2>/dev/null && { _shade_size $st[1]; right="%F{8}$REPLY%f" }
    fi
    [[ -n $m ]] && right="%F{$_shade_mark_col[$m]}$m%f  $right"
    _shade_cell "%F{8}${${${i:#$#all}:+├}:-└}%f $name" "$right" $W
    lines+=("$REPLY")
  done
  _shade_box $_sc[border] $W "${lines[@]}"
  _shade_say "${reply[@]}"
}

# many entries: names in columns (directories first), git marks after the name
_shade_ls_grid() {
  local -a dirs=(*(Nn/)) files=(*(Nn^/)) all cells
  all=($dirs $files)
  local -i W; _shade_box_width; W=$REPLY
  local rel=
  typeset -gA _shade_mark=()
  if [[ -n $_shade_top ]]; then
    _shade_marks
    _shade_rel $PWD; rel=${REPLY#/}; [[ -n $rel ]] && rel+=/
  fi
  local -i maxw=0 i r c n=$#all
  local e s
  for e in $all; do (( $#e + 3 > maxw )) && maxw=$(( $#e + 3 )); done
  (( maxw > 30 )) && maxw=30
  local -i cols=$(( (W + 2) / (maxw + 2) )); (( cols < 1 )) && cols=1
  local -i rows=$(( (n + cols - 1) / cols ))
  for e in $all; do
    local m=${_shade_mark[$rel$e]} col=15 tail=
    if [[ -d $e ]]; then col=5 tail=/
    elif [[ -L $e ]]; then col=6
    elif [[ -x $e ]]; then col=2
    fi
    _shade_cut "$e" $(( maxw - 1 - $#tail ))
    s="%F{$col}$REPLY$tail%f"
    [[ -n $m ]] && s+=" %F{$_shade_mark_col[$m]}$m%f"
    _shade_cell "$s" "" $maxw
    cells+=("$REPLY")
  done
  local -a lines
  local line
  for (( r = 1; r <= rows; r++ )); do
    line=
    for (( c = 0; c < cols; c++ )); do
      i=$(( c * rows + r ))
      (( i <= n )) && line+="${line:+  }${cells[i]}"
    done
    lines+=("$line")
  done
  local -i nd=$#dirs nf=$#files
  lines+=("" "%F{8}$nd folder${${nd:#1}:+s} · $nf file${${nf:#1}:+s}%f")
  _shade_box $_sc[border] $W "${lines[@]}"
  _shade_say "${reply[@]}"
}

# ---------------------------------------------------------------- every command in a box

# Each command line writes to a pty the width of the box, owned by boxer.py, which draws its output
# in a box under the rail (cursor moves, colours, progress lines and all) and steps aside for
# full-screen programs and typed input. SHADE_BOX=0 turns it off.
typeset -g  SHADE_BOX=${SHADE_BOX:-1}
typeset -g  _shade_box_pid _shade_box_fd _shade_box_o _shade_box_e   # no "=0": a re-source mid-command keeps them

_shade_box_start() {
  (( SHADE_BOX && ! ${_shade_box_pid:-0} )) || return 0
  [[ -o interactive && -t 1 && -n $TTY ]] || return 0
  (( $+commands[python3] )) || return 0
  # lines that must keep the terminal: replacing or leaving the shell, starting background jobs
  setopt local_options extended_glob
  [[ $1 == [[:space:]]#(exec|exit|logout|bye|disown|bg)([[:space:]]*|) ]] && return 0
  [[ $1 == *[^\&]'&'[[:space:]]# || $1 == *'&'[\!\|][[:space:]]# ]] && return 0

  local -i W; _shade_box_width; W=$REPLY
  _shade_rail_raw; local rail=$REPLY
  local b=${_sc[border]#\#}
  local bc=$'\e[38;2;'"$(( 16#${b[1,2]} ));$(( 16#${b[3,4]} ));$(( 16#${b[5,6]} ))m"
  local fd
  local hello
  exec {fd}< <(SHADE_W=$W SHADE_ROWS=$LINES SHADE_COLS=$COLUMNS SHADE_RAIL=$rail SHADE_BC=$bc SHADE_TTY=$TTY \
                 exec python3 -I $SHADE_DIR/boxer.py 2>/dev/null)
  if ! IFS= read -r -t 2 -u $fd hello || [[ $hello != <->' '/dev/pts/<-> ]]; then
    exec {fd}<&-
    return 0
  fi
  _shade_box_fd=$fd _shade_box_pid=${hello%% *}
  exec {_shade_box_o}>&1 {_shade_box_e}>&2
  exec >${hello#* } 2>&1
}

# put the terminal back and let the box close; called first thing in precmd
_shade_box_end() {
  if (( ! ${_shade_box_pid:-0} )); then
    # safety net: output left on another terminal (a box that was never closed) comes home
    if [[ -n $TTY && -t 1 && ! /dev/fd/1 -ef $TTY ]]; then exec >$TTY 2>&1; fi
    return 0
  fi
  exec >&$_shade_box_o 2>&$_shade_box_e {_shade_box_o}>&- {_shade_box_e}>&-
  kill -USR1 $_shade_box_pid 2>/dev/null
  local ack
  IFS= read -r -t 3 -u $_shade_box_fd ack
  exec {_shade_box_fd}<&-
  _shade_box_pid=0 _shade_box_fd=0 _shade_box_o=0 _shade_box_e=0
}

add-zsh-hook preexec _shade_box_start

unalias ls 2>/dev/null   # oh-my-zsh's lib aliases it
function ls {
  if [[ -t 1 ]] && (( ! $# )); then _shade_ls
  else command eza --group-directories-first "$@"
  fi
}
