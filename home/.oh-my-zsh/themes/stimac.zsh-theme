# pmcgee.zsh-theme

# Load the datetime module to unlock $EPOCHREALTIME
zmodload zsh/datetime

setopt prompt_subst
setopt interactivecomments

autoload -Uz add-zsh-hook

# ----------------------------
# timing variables
# ----------------------------
_last_cmd_start=0
_exec_time=""
_last_exit_status=""

# capture start time
preexec() {
  _last_cmd_start=$EPOCHREALTIME
}

# compute duration + rebuild prompt
precmd() {
  # Must be captured before anything else touches $?.
  local last_status=$?

  if [[ -n "$_last_cmd_start" && "$_last_cmd_start" -ne 0 ]]; then
    local end=$EPOCHREALTIME
    # Use floating-point evaluation
    local diff=$(( end - _last_cmd_start ))

    # Format explicitly to 5 decimal places
    _exec_time=" $(printf "%.5fs" $diff)"
    _last_exit_status=$last_status
  else
    # First run or empty fallback
    _exec_time=" 0.00000s"
    _last_exit_status=""
  fi

  # Reset so it doesn't carry over if a blank command is entered
  _last_cmd_start=0

  PROMPT="$(prompt)"
}

# right-side clock
RPROMPT='%{$fg_bold[cyan]%}%D{%H:%M:%S}%{$reset_color%}'

# ----------------------------
# helpers
# ----------------------------

# Walk up from $PWD looking for any of the given filenames.
_upward_file_exists() {
  local dir="$PWD"
  local f
  while true; do
    for f in "$@"; do
      [[ -e "$dir/$f" ]] && return 0
    done
    [[ "$dir" == "/" ]] && return 1
    dir="$(dirname "$dir")"
  done
}

# ----------------------------
# main prompt
# ----------------------------
prompt() {
  local topline="$(prompt_topline)"
  local jobsline="$(prompt_jobs_line)"
  local sshline="$(prompt_ssh_line)"
  local gitline="$(prompt_git_line)"
  local runtimeline="$(prompt_runtime_line)"
  local pwdline="$(prompt_pwd_line)"
  local bottomline="$(prompt_dollar_line)"

  local badges="$jobsline$sshline$gitline"
  [[ -n "$runtimeline" ]] && badges+=$'\n'"$runtimeline"

  local badges_sep=""
  [[ -n "$badges" ]] && badges_sep=$'\n'

  printf "%s\n%s%s%s\n%s" \
    "$topline" \
    "$badges" \
    "$badges_sep" \
    "$pwdline" \
    "$bottomline"
}

# ----------------------------
# lines
# ----------------------------
prompt_topline() {
  local root_badge=""
  if [[ "$EUID" -eq 0 ]]; then
    root_badge="%{$fg_bold[red]%} %{$reset_color%}"
  fi

  local exit_badge=""
  if [[ -n "$_last_exit_status" ]]; then
    if [[ "$_last_exit_status" -eq 0 ]]; then
      exit_badge=" %{$fg_bold[green]%}✓%{$reset_color%}"
    else
      exit_badge=" %{$fg_bold[red]%}✗($_last_exit_status)%{$reset_color%}"
    fi
  fi

  local shlvl_badge=""
  if [[ "$SHLVL" -gt 1 ]]; then
    shlvl_badge=" %{$fg_bold[magenta]%}L$SHLVL%{$reset_color%}"
  fi

  echo "%{$fg_bold[blue]%}╭─ %{$reset_color%}${root_badge}%{$fg_bold[white]%}$USER%{$fg_bold[cyan]%}@%{$fg_bold[red]%}$HOST%{$reset_color%}%{$fg[white]%}$_exec_time%{$reset_color%}$exit_badge$shlvl_badge"
}

prompt_jobs_line() {
  local job_count=${#jobstates}
  if (( job_count > 0 )); then
    echo "%{$fg_bold[blue]%}│ %{$fg_bold[yellow]%}󰒓 $job_count job(s) running%{$reset_color%}"
  fi
}

prompt_ssh_line() {
  local ip=""

  if [[ -n "$SSH_CONNECTION" ]]; then
    ip="${SSH_CONNECTION#* }"
    ip="${ip%% *}"
  fi

  if [[ -n "$ip" ]]; then
    echo "%{$fg_bold[blue]%}│ %{$fg_bold[white]%} $ip%{$reset_color%}"
  fi
}

prompt_git_line() {
  git rev-parse --is-inside-work-tree &>/dev/null || return

  local branch
  branch="$(git symbolic-ref --short HEAD 2>/dev/null || git rev-parse --short HEAD 2>/dev/null)"
  [[ -n "$branch" ]] || return

  local dirty_badge="%{$fg_bold[green]%}✓%{$reset_color%}"
  if [[ -n "$(git status --porcelain 2>/dev/null)" ]]; then
    dirty_badge="%{$fg_bold[red]%}✗%{$reset_color%}"
  fi

  local ahead_behind=""
  local counts
  counts="$(git rev-list --left-right --count 'HEAD...@{upstream}' 2>/dev/null)"
  if [[ -n "$counts" ]]; then
    local ahead="${counts%%$'\t'*}"
    local behind="${counts##*$'\t'}"
    [[ "$ahead" -gt 0 ]] && ahead_behind+=" %{$fg_bold[cyan]%}⇡$ahead%{$reset_color%}"
    [[ "$behind" -gt 0 ]] && ahead_behind+=" %{$fg_bold[magenta]%}⇣$behind%{$reset_color%}"
  fi

  echo "%{$fg_bold[blue]%}│ %{$fg_bold[white]%} $branch $dirty_badge$ahead_behind%{$reset_color%}"
}

prompt_runtime_line() {
  local seg=""

  if [[ -n "$VIRTUAL_ENV" ]]; then
    local venv_name
    venv_name="$(basename "$VIRTUAL_ENV")"
    # The default .venv is always active, so it's not worth showing.
    if [[ "$venv_name" != ".venv" ]]; then
      seg=" $venv_name"
    fi
  fi

  if [[ -z "$seg" ]]; then
    if _upward_file_exists bun.lockb bunfig.toml; then
      seg=" bun"
    elif _upward_file_exists package.json; then
      seg=" node"
    fi
  fi

  [[ -n "$seg" ]] && echo "%{$fg_bold[blue]%}│ %{$fg_bold[yellow]%}$seg%{$reset_color%}"
}

prompt_pwd_line() {
  echo "%{$fg_bold[blue]%}├─ %{$fg_bold[cyan]%}%~%{$reset_color%}"
}

prompt_dollar_line() {
  local symbol="$"
  [[ "$EUID" -eq 0 ]] && symbol="#"
  echo "%{$fg_bold[blue]%}╰─ %{$fg_bold[green]%}$symbol %{$reset_color%}"
}
