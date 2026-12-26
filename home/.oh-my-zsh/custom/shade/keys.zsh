# shade keys:
#   did you mean   command_not_found_handler suggests the closest command
#   ctrl-g o/c/a   while a rebase / merge / cherry-pick / revert stops: open the
#                  conflicted files in nvim, continue, abort (the panel under the
#                  prompt lists them)
#   ctrl-t         jump: repo tree, frecent places, other repos, with a preview
#                  (bound from .zshrc after fzf's own keys load)
# Sourced by the shade theme.

# ---------------------------------------------------------------- did you mean

# optimal string alignment distance (edits + swaps of neighbours) → REPLY
_shade_osa() {
  local a=$1 b=$2
  local -i n=$#a m=$#b w=$(( $#b + 1 )) i j cost del ins sub tr v
  local -a d
  for (( i = 0; i <= n; i++ )); do d[i*w+1]=$i; done
  for (( j = 0; j <= m; j++ )); do d[j+1]=$j; done
  for (( i = 1; i <= n; i++ )); do
    for (( j = 1; j <= m; j++ )); do
      if [[ $a[i] == "$b[j]" ]]; then cost=0; else cost=1; fi
      del=$(( d[(i-1)*w+j+1] + 1 )) ins=$(( d[i*w+j] + 1 )) sub=$(( d[(i-1)*w+j] + cost ))
      v=$(( del < ins ? del : ins )); (( sub < v )) && v=sub
      if (( i > 1 && j > 1 )) && [[ $a[i] == "$b[j-1]" && $a[i-1] == "$b[j]" ]]; then
        tr=$(( d[(i-2)*w+j-1] + 1 )); (( tr < v )) && v=tr
      fi
      d[i*w+j+1]=$v
    done
  done
  REPLY=$d[n*w+m+1]
}

command_not_found_handler() {
  local cmd=$1 best= c
  local -i n=$#cmd maxd=$(( $#cmd > 4 ? 2 : 1 )) bestd=99
  local -a pool=(${(k)commands} ${(k)aliases} ${(k)functions})
  for c in ${pool:#_*}; do
    (( $#c - n <= maxd && n - $#c <= maxd )) || continue
    [[ $c[1] == "$cmd[1]" || $c[1] == "$cmd[2]" ]] || continue
    _shade_osa $cmd $c
    (( REPLY < bestd )) && { bestd=$REPLY; best=$c }
  done
  (( bestd <= maxd )) || best=

  {
    _shade_say "%F{1}zsh: command not found: ${cmd//\%/%%}%f"
    if [[ -n $best ]]; then
      local -a rest=("${@[2,-1]}")
      rest=(${(q-)rest})
      local line=$best
      (( $#rest )) && line+=" ${(j: :)rest}"
      _shade_say "      %F{8}did you mean%f %F{11}${line//\%/%%}%F{8}?%f   %K{$_sc[border]}%F{7} tab %k%f %F{8}to fix%f"
      print -r -- $line >| $_shade_cache/fix-$$     # this runs in a subshell; precmd picks it up
    fi
  } >&2
  return 127
}

# tab on an empty line after a typo takes the suggestion; otherwise it completes as before
shade-tab() {
  if [[ -z $BUFFER && -n $_shade_fix ]]; then
    BUFFER=$_shade_fix CURSOR=${#_shade_fix} _shade_fix=
    return
  fi
  if (( $+widgets[fzf-completion] )); then zle fzf-completion
  else zle expand-or-complete
  fi
}
zle -N shade-tab

# ---------------------------------------------------------------- conflicts

typeset -g _shade_onto_sha= _shade_onto_name=

# rows for the panel the theme draws under the input line → reply
_shade_conflict_rows() {
  reply=()
  local label=${(U)_shade_op_label[$_sg_op]} head
  head="%F{$_sc[warn]}$label%f"
  [[ -n $_sg_step ]] && head+=" %F{15}$_sg_step%f"

  if [[ $_sg_op == rebase && -r $_shade_gitdir/rebase-merge/onto ]]; then
    local sha=$(<$_shade_gitdir/rebase-merge/onto)
    if [[ $sha != $_shade_onto_sha ]]; then
      _shade_onto_sha=$sha
      _shade_onto_name=$(git name-rev --name-only --no-undefined --refs='refs/remotes/*' --refs='refs/heads/*' $sha 2>/dev/null)
      _shade_onto_name=${${_shade_onto_name#remotes/}%%[~^]*}
      [[ -n $_shade_onto_name ]] || _shade_onto_name=${sha[1,7]}
    fi
    head+="  %F{8}onto%f %F{12}${_shade_onto_name//\%/%%}%f"
  fi

  local -a files=(${(f)"$(git -C $_shade_top diff --name-only --diff-filter=U 2>/dev/null)"})
  if (( $#files == 1 )); then head+=" %F{8}· 1 file in conflict%f"
  elif (( $#files )); then    head+=" %F{8}· $#files files in conflict%f"
  fi
  reply+=("$head")

  local cont="%F{15}ctrl g c%f %F{8}continue%f  %F{15}ctrl g a%f %F{8}abort%f"
  local keys="%F{15}ctrl g o%f %F{8}open in nvim%f  $cont"
  _shade_box_width; local -i W=$REPLY
  _shade_w $keys; local -i kw=$REPLY
  if (( ! $#files )); then
    reply+=("  %F{5}no conflicts left%f %F{8}· ready to continue%f"$'\x1f'"$cont")
    return
  fi
  local f rel
  local -i i hunks
  for (( i = 1; i <= $#files && i <= 3; i++ )); do
    f=$files[i]
    hunks=$(grep -c '^<<<<<<<' -- $_shade_top/$f 2>/dev/null)
    rel=${${:-$_shade_top/$f}#$PWD/}
    local row="  %F{15}${rel//\%/%%}%f  %F{1}<<<%f %F{7}$hunks hunk${${hunks:#1}:+s}%f %F{1}>>>%f"
    if (( i == 1 )); then
      _shade_w $row
      if (( REPLY + kw + 2 <= W )); then row+=$'\x1f'"$keys"; else local keyrow=1; fi
    fi
    reply+=("$row")
  done
  (( $#files > 3 )) && reply+=("  %F{8}… $(( $#files - 3 )) more%f")
  (( ${keyrow:-0} )) && reply+=($'\x1f'"$keys")   # too narrow to share the first row
}

_shade_conflict_cmd() {   # $1 continue|abort → REPLY = git command, or empty
  _shade_git_op
  REPLY=
  case $_sg_op in
    (rebase|am|merge|cherry-pick|revert) REPLY="git $_sg_op --$1" ;;
    (bisect) [[ $1 == abort ]] && REPLY='git bisect reset' ;;
  esac
}

shade-conflict-open() {
  [[ -n $_shade_top ]] || return
  local -a files=(${(f)"$(git -C $_shade_top diff --name-only --diff-filter=U 2>/dev/null)"})
  if (( ! $#files )); then zle -M 'no files in conflict'; return; fi
  files=(${files/#/$_shade_top/})
  files=(${files#$PWD/})
  BUFFER="nvim -- ${(j: :)${(q)files}}"
  zle accept-line
}

shade-conflict-continue() {
  _shade_conflict_cmd continue
  [[ -n $REPLY ]] || { zle -M 'nothing to continue'; return }
  BUFFER=$REPLY
  zle accept-line
}

shade-conflict-abort() {
  _shade_conflict_cmd abort
  [[ -n $REPLY ]] || { zle -M 'nothing to abort'; return }
  BUFFER=$REPLY
  zle accept-line
}

zle -N shade-conflict-open
zle -N shade-conflict-continue
zle -N shade-conflict-abort
bindkey '^Go' shade-conflict-open
bindkey '^Gc' shade-conflict-continue
bindkey '^Ga' shade-conflict-abort

# ---------------------------------------------------------------- ctrl-t jump

shade-jump() {
  local state; state=$(mktemp -t shade-jump.XXXXXX) || return
  print -r -- ${_shade_top:-$PWD} >| $state
  local j=$SHADE_DIR/jump sel
  local colours="fg:7,fg+:15,bg+:$_sc[t3],hl:11,hl+:11,border:$_sc[border],label:8,prompt:11,pointer:11,info:8,footer:8,separator:$_sc[border],scrollbar:8,preview-border:$_sc[border],gutter:-1"
  sel=$(SHADE_JUMP_STATE=$state SHADE_JUMP_HERE=$PWD "$j" list |
    SHADE_JUMP_STATE=$state SHADE_JUMP_HERE=$PWD fzf --ansi --delimiter=$'\t' --with-nth=2,3 --nth=1 --tiebreak=index \
      --layout=reverse --height='~70%' --min-height=18 --border=rounded \
      --border-label=' ctrl t jump ' --border-label-pos=-3 --prompt=$'\ue30c  ' --pointer='▎' --gutter=' ' --info=inline-right \
      --color=$colours \
      --preview="$j preview {1}" --preview-window='right,45%,border-left,<36(hidden)' \
      --footer=$'\ue044 cd   tab preview   ctrl o files   alt ↑ parent' \
      --bind='tab:toggle-preview' \
      --bind="ctrl-o:execute-silent($j open {1})" \
      --bind="alt-up:reload($j up)")
  rm -f -- $state
  if [[ -z $sel ]]; then zle reset-prompt; return; fi
  local target=${sel%%$'\t'*}
  [[ -d $target ]] || target=${target:h}
  builtin cd -- $target || { zle reset-prompt; return }
  _shade_refresh
  zle reset-prompt
}
zle -N shade-jump
