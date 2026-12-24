#!/usr/bin/env zsh

# Colour depth 0 means "emit nothing": NO_COLOR set, or stdout not a terminal.
# FORCE_COLOR wins over both, the same precedence chalk gives @kud/ink-ui, so a
# script piped through `less -R` or a test harness can ask for colour back.
# Decided once at source time, as the reference does, and the `-t 1` test has to
# sit here rather than inside a `$(...)` — a command substitution's stdout is the
# capture pipe, so from inside one stdout is never a terminal.
_SHUI_COLOR_DEPTH=$(tput colors 2>/dev/null || echo 8)
if [[ -n "${FORCE_COLOR:-}" && "${FORCE_COLOR}" != 0 ]]; then
  :
elif [[ -n "${NO_COLOR:-}" || ! -t 1 ]]; then
  _SHUI_COLOR_DEPTH=0
fi
_SHUI_TERMINAL_WIDTH=$(tput cols 2>/dev/null || echo 80)

_shui_sgr() {
  (( _SHUI_COLOR_DEPTH == 0 )) && return
  printf '\033[%sm' "$1"
}

_shui_color() {
  local c256="$1" c16="$2"
  (( _SHUI_COLOR_DEPTH == 0 )) && return
  [[ $_SHUI_COLOR_DEPTH -ge 256 ]] && printf '\033[%sm' "$c256" || printf '\033[%sm' "$c16"
}

_shui_bg_color() {
  local c256="$1" c16="$2"
  (( _SHUI_COLOR_DEPTH == 0 )) && return
  [[ $_SHUI_COLOR_DEPTH -ge 256 ]] && printf '\033[%sm' "$c256" || printf '\033[%sm' "$c16"
}

_shui_repeat() {
  local char="$1" count="$2" result=""
  local i
  for ((i=0; i<count; i++)); do result+="$char"; done
  printf '%s' "$result"
}

# How many COLUMNS a string occupies once its escapes are stripped — the number
# every component pads against.
#
# This counted BYTES until now (`wc -c`), so any multi-byte character made the
# caller pad short by bytes-minus-characters: a table cell holding an em dash
# came out two columns narrow and walked the right-hand border off the grid, and
# a box or row with non-ASCII content drifted the same way. Nothing looked wrong
# in the callers — their padding maths was correct and the measurement was not,
# which is how it survived every table anyone had drawn with it.
#
# Three fixes in the same three lines:
#
#   · characters, not bytes — ${#s} under MULTIBYTE, which zsh sets by default;
#   · no `echo` — it expands backslash escapes in zsh, so a value carrying a
#     literal \t or \n was measured after mangling rather than as written;
#   · no forks — this ran echo | sed | wc | tr for EVERY cell of every table.
#
# Astral-plane emoji are then counted twice, because they occupy two columns and
# shui ships an emoji icon set. Nerd Font glyphs deliberately are NOT in that
# range: they live in the private use area and render single-width.
#
# That range only means something under a UTF-8 locale. Anywhere else the two
# escapes are not characters at all, the bracket expression falls apart, and
# what is left of it matches the hyphen: `--flag` measured 8, and every column
# padded against an option name came out short by its hyphens. So the emoji
# pass runs only where an emoji can exist; the probe is the one shui.zsh uses.
eval ": \$'\\U2713'" 2>/dev/null && typeset -gi _SHUI_UTF8=1 || typeset -gi _SHUI_UTF8=0

_shui_visible_len() {
  emulate -L zsh
  setopt extended_glob

  local s="${1//$'\e'\[[0-9;]#[a-zA-Z]/}"
  local -i len=${#s}

  if (( _SHUI_UTF8 )); then
    local wide="${s//[^$'\U1F300'-$'\U1FAFF']/}"
    (( len += ${#wide} ))
  fi

  print -r -- "$len"
}

# One colour role of the CLI design system (src/tokens/spec.zsh) as an SGR
# sequence, in REPLY: `_shui_role_sgr <role> <38|48> [depth]`, 38 for the
# foreground, 48 for the fill. At 256 colours it is the role's 256 index; below,
# or where the spec leaves a role off the 256 grid, its 16-colour index (8–15
# as the bright 90–97 / 100–107). Depth 0 is empty, like every other colour.
_shui_role_sgr() {
  local role=$1 layer=$2 depth=${3:-$_SHUI_COLOR_DEPTH}
  REPLY=""
  (( depth == 0 )) && return
  local c256=${SHUI_SPEC_ANSI256[$role]} c16=${SHUI_SPEC_ANSI16[$role]}
  if (( depth >= 256 )) && [[ -n $c256 ]]; then
    REPLY=$'\e['"${layer};5;${c256}m"
  else
    local -i base=$(( layer == 38 ? 30 : 40 )) index=$c16
    if (( index >= 8 )); then
      base=$(( base + 60 )) index=$(( index - 8 ))
    fi
    REPLY=$'\e['"$(( base + index ))m"
  fi
}

# Sets every role token from the spec: SHUI_COLOR_<ROLE> and SHUI_BG_<ROLE> for
# each role, SHUI_INK_BLACK and SHUI_INK_WHITE, and the old hue-named tokens as aliases of their role. A theme calls it with a depth to
# pin one (minimal: 16, plain: 0); without, the terminal's own decides.
_shui_theme_roles() {
  local depth=${1:-$_SHUI_COLOR_DEPTH} role name REPLY
  for role in $SHUI_SPEC_ROLES; do
    name=${SHUI_SPEC_ROLE_TOKEN[$role]}
    _shui_role_sgr $role 38 $depth; typeset -g "SHUI_COLOR_${name}=$REPLY"
    _shui_role_sgr $role 48 $depth; typeset -g "SHUI_BG_${name}=$REPLY"
  done

  for name in black white; do
    REPLY=""
    if (( depth >= 256 )); then
      REPLY=$'\e[38;5;'"${SHUI_SPEC_INK256[$name]}m"
    elif (( depth > 0 )); then
      local -i index=${SHUI_SPEC_INK16[$name]} base=30
      if (( index >= 8 )); then
        base=$(( base + 60 )) index=$(( index - 8 ))
      fi
      REPLY=$'\e['"$(( base + index ))m"
    fi
    typeset -g "SHUI_INK_${(U)name}=$REPLY"
  done

  # Deprecated hue names, kept one release as aliases of their role. The spec
  # names colours by role (tokens.json, rules.noHueNames); new code uses the
  # role token on the right.
  typeset -g SHUI_COLOR_PRIMARY=$SHUI_COLOR_ACCENT
  typeset -g SHUI_COLOR_DANGER=$SHUI_COLOR_ERROR
  typeset -g SHUI_COLOR_CYAN=$SHUI_COLOR_INFO
  typeset -g SHUI_COLOR_MAGENTA=$SHUI_COLOR_GROUP
  typeset -g SHUI_COLOR_WHITE=$SHUI_INK_WHITE
  typeset -g SHUI_COLOR_BOLD_WHITE=${SHUI_BOLD}${SHUI_INK_WHITE}
  typeset -g SHUI_BG_PRIMARY=$SHUI_BG_ACCENT
}
