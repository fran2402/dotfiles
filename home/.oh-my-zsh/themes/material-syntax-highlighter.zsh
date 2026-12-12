
ZSH_HIGHLIGHT_HIGHLIGHTERS=(main pattern)
typeset -A ZSH_HIGHLIGHT_STYLES

HL_FG=default   # ANSI colour numbers, not hex: they follow kitty's palette, which apptheme.py
                # (quickshell/shade/scripts) generates from the wallpaper (Material You)
HL_CMD=4        # primary
HL_DIR=6
HL_STR=2
HL_CHA=10
HL_NUM=3
HL_VAR=1
HL_MOD=11
HL_ASS=14
HL_COM=8
HL_KEY=5        # tertiary
HL_BRA=13
HL_ERR=9

ZSH_HIGHLIGHT_STYLES[root]='bg=red'

ZSH_HIGHLIGHT_STYLES[comment]="fg=$HL_COM"

ZSH_HIGHLIGHT_STYLES[alias]="fg=$HL_CMD"
ZSH_HIGHLIGHT_STYLES[suffix-alias]="fg=$HL_CMD"
ZSH_HIGHLIGHT_STYLES[global-alias]="fg=$HL_CMD,bold,underline"
ZSH_HIGHLIGHT_STYLES[function]="fg=$HL_CMD"
ZSH_HIGHLIGHT_STYLES[command]="fg=$HL_CMD,bold"
ZSH_HIGHLIGHT_STYLES[precommand]="fg=$HL_CMD,italic"
ZSH_HIGHLIGHT_STYLES[autodirectory]="fg=$HL_DIR,italic"

ZSH_HIGHLIGHT_STYLES[builtin]="fg=$HL_CMD,underline"
ZSH_HIGHLIGHT_STYLES[reserved-word]="fg=$HL_KEY"
ZSH_HIGHLIGHT_STYLES[hashed-command]="fg=$HL_CMD"

ZSH_HIGHLIGHT_STYLES[single-hyphen-option]="fg=$HL_MOD"
ZSH_HIGHLIGHT_STYLES[double-hyphen-option]="fg=$HL_MOD"
ZSH_HIGHLIGHT_STYLES[back-quoted-argument]="fg=$HL_MOD"

ZSH_HIGHLIGHT_STYLES[commandseparator]="fg=$HL_COM"

ZSH_HIGHLIGHT_STYLES[command-substitution-delimiter]="fg=$HL_NUM"
#ZSH_HIGHLIGHT_STYLES[command-substitution-delimiter-unquoted]="fg=$HL_NUM"
ZSH_HIGHLIGHT_STYLES[command-substitution-delimiter-quoted]="fg=$HL_NUM,bold"
ZSH_HIGHLIGHT_STYLES[process-substitution-delimiter]="fg=$HL_NUM"

ZSH_HIGHLIGHT_STYLES[back-quoted-argument-delimiter]="fg=$HL_NUM"
ZSH_HIGHLIGHT_STYLES[back-double-quoted-argument]="fg=$HL_ASS"
ZSH_HIGHLIGHT_STYLES[back-dollar-quoted-argument]="fg=$HL_ASS"

#ZSH_HIGHLIGHT_STYLES[command-substitution-quoted]="fg=$HL_MOD"
#ZSH_HIGHLIGHT_STYLES[command-substitution]="fg=?"
#ZSH_HIGHLIGHT_STYLES[command-substitution-unquoted]="fg=?"
#ZSH_HIGHLIGHT_STYLES[process-substitution]="fg=?"
ZSH_HIGHLIGHT_STYLES[arithmetic-expansion]="fg=$HL_NUM"
ZSH_HIGHLIGHT_STYLES[single-quoted-argument]="fg=$HL_CHA"
ZSH_HIGHLIGHT_STYLES[single-quoted-argument-unclosed]="fg=$HL_ERR"
ZSH_HIGHLIGHT_STYLES[double-quoted-argument]="fg=$HL_STR"
ZSH_HIGHLIGHT_STYLES[double-quoted-argument-unclosed]="fg=$HL_ERR"
ZSH_HIGHLIGHT_STYLES[rc-quote]="fg=$HL_STR,underline"

## Variables
ZSH_HIGHLIGHT_STYLES[dollar-quoted-argument]="fg=$HL_VAR"
ZSH_HIGHLIGHT_STYLES[dollar-quoted-argument-unclosed]="fg=$HL_ERR"
ZSH_HIGHLIGHT_STYLES[dollar-double-quoted-argument]="fg=$HL_VAR"
ZSH_HIGHLIGHT_STYLES[assign]="fg=$HL_VAR,bold"
ZSH_HIGHLIGHT_STYLES[named-fd]="fg=$HL_DIR"
ZSH_HIGHLIGHT_STYLES[numeric-fd]="fg=$HL_ASS"

ZSH_HIGHLIGHT_STYLES[unknown-token]="fg=$HL_ERR"
ZSH_HIGHLIGHT_STYLES[path]="fg=$HL_DIR,underline"
#ZSH_HIGHLIGHT_STYLES[path_pathseparator]="fg=$HL_DIR"
ZSH_HIGHLIGHT_STYLES[path_prefix]="fg=$HL_DIR"
ZSH_HIGHLIGHT_STYLES[path_prefix_pathseparator]="fg=$HL_DIR,bold"
ZSH_HIGHLIGHT_STYLES[globbing]="fg=$HL_NUM,bold"
ZSH_HIGHLIGHT_STYLES[history-expansion]="fg=$HL_BRA"

ZSH_HIGHLIGHT_STYLES[redirection]="fg=$HL_BRA"
ZSH_HIGHLIGHT_STYLES[arg0]="fg=$HL_FG"
ZSH_HIGHLIGHT_STYLES[default]="fg=$HL_FG"
ZSH_HIGHLIGHT_STYLES[cursor]="fg=15"

typeset -gA ZSH_HIGHLIGHT_PATTERNS

ZSH_HIGHLIGHT_PATTERNS+=('rm -rf *' "fg=$HL_CMD,bold,underline")
ZSH_HIGHLIGHT_PATTERNS+=('sudo' "fg=$HL_CMD,bold,underline")
ZSH_HIGHLIGHT_PATTERNS+=('suod' "fg=$HL_CMD,bold,underline")
ZSH_HIGHLIGHT_PATTERNS+=('==' "fg=$HL_ASS")
ZSH_HIGHLIGHT_PATTERNS+=('\' "fg=$HL_ASS")
ZSH_HIGHLIGHT_PATTERNS+=('\e\[*m' "fg=$HL_ASS,bold")
ZSH_HIGHLIGHT_PATTERNS+=('\x1b\[*m' "fg=$HL_ASS,bold")
ZSH_HIGHLIGHT_PATTERNS+=('\033\[*m' "fg=$HL_ASS,bold")
