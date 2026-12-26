#!/usr/bin/env zsh

_shui_util() {
  local type="$1"

  case "$type" in
    terminal-size)
      local width height
      width=$(tput cols 2>/dev/null || echo 80)
      height=$(tput lines 2>/dev/null || echo 24)
      printf '%sx%s\n' "$width" "$height"
      ;;
  esac
}

# Under this many columns a component draws its narrow form. Public: a caller
# that lays out around a component reads it rather than writing 60.
typeset -gi SHUI_NARROW_COLUMNS=60

# The least room a wrapped column is worth: under it the text takes the line
# below instead of a ribbon three words wide.
typeset -gi _SHUI_WRAP_MIN=16

# Columns of the terminal behind file descriptor $1, or 0 when it is not one:
# a pipe has no edge, so nothing sent down it is ever wrapped. Sets REPLY.
_shui_cols_of() {
  local -a reply
  REPLY=0
  [[ -t ${1:-1} ]] || return 0
  _shui_tty_size
  REPLY=$reply[2]
}

# _shui_wrap_hang <cols> <prefix> <text>: <prefix><text> for a terminal <cols>
# wide, broken at a word, later lines hanging under the first character of
# <text>. Left whole when <cols> is 0, when it fits, when the room after the
# prefix is under _SHUI_WRAP_MIN, and when the text carries a backslash or a
# newline of its own (`echo -e` reads those, and a line count made here would
# be wrong). Sets reply to the lines.
_shui_wrap_hang() {
  emulate -L zsh
  local -i cols=$1 hang
  local prefix="$2" text="$3" line REPLY
  local -a lines
  reply=("${prefix}${text}")
  (( cols > 0 )) || return 0
  [[ "$text" == *[\\$'\n']* ]] && return 0
  _shui_timeline_width "$prefix"
  hang=$REPLY
  (( cols - hang >= _SHUI_WRAP_MIN )) || return 0
  _shui_timeline_wrap $(( cols - hang )) "$text"
  lines=("${reply[@]}")
  reply=("${prefix}${lines[1]}")
  for line in "${lines[@]:1}"; do reply+=("${(l:hang:)}${line}"); done
}

# The terminal's rows and columns, asked of the tty itself on every call:
# $LINES and $COLUMNS are 0 in a script and stale after a resize, and the value
# loaded at source time is stale by definition. Sets reply=(rows cols); with no
# terminal to ask, 24×80.
_shui_tty_size() {
  local size
  # The braces matter: redirections are opened left to right, so a 2>/dev/null
  # on the command itself comes too late to hide a /dev/tty that cannot be opened.
  { size=$(stty size </dev/tty) } 2>/dev/null
  reply=(${=size})
  (( ${#reply} == 2 && reply[1] > 0 && reply[2] > 0 )) || reply=(24 80)
  # With the full screen up, a component lives in the body: its rows are the
  # body's, measured after the frame has caught up with any resize.
  if _shui_screen_active; then
    local REPLY
    _shui_screen_tick
    _shui_screen_body_rows
    reply[1]=$REPLY
  fi
}

# An icon and the space that follows it, or nothing at all. An icon set may leave
# a glyph empty (SHUI_ICONS=none blanks every one), and an empty glyph must not
# keep its gutter: the label would start one column in, behind a cell that is
# not there. Sets REPLY.
# `--` ends a component's options: the first standalone `--` is dropped and
# every argument after it is taken literally, so `shui info -- -h` prints "-h"
# and `shui text -- success` prints "success". Components with an option loop
# stop at `--` themselves; the ones that take only positional text call this.
# Without a `--` the arguments come back unchanged. Sets reply.
_shui_positional() {
  local -i i=${argv[(i)--]}
  reply=("${(@)argv[1,i-1]}" "${(@)argv[i+1,-1]}")
}

_shui_icon_cell() {
  local color="$1" icon="$2"
  REPLY="${icon:+${color}${icon}${SHUI_RESET} }"
}

# Display text for a caller's string: escape sequences removed, any other
# control character (tab, newline, a stray escape) turned into a space. Every
# component that redraws in place counts on one string being one row of a known
# width; a newline or a colour code inside it breaks that count. Sets REPLY.
_shui_plain() {
  emulate -L zsh
  setopt extended_glob
  local s="${1//$'\e'\[[0-9;?]#[@-~]/}"
  REPLY="${s//[[:cntrl:]]/ }"
}

# $1 cut to at most $2 columns, ending in an ellipsis when anything was cut.
# Columns, not characters: a CJK character or an emoji takes two. Sets REPLY.
_shui_fit() {
  emulate -L zsh
  local text="$1"
  local -i width=$2
  if (( ${(m)#text} <= width )); then
    REPLY="$text"
    return
  fi
  if (( width <= 0 )); then
    REPLY=""
    return
  fi
  text="${text[1,width-1]}"
  while (( ${(m)#text} > width - 1 )); do text="${text[1,-2]}"; done
  REPLY="${text}…"
}

# How many rows the cursor must climb to reach the top of a block it drew, given
# the visible width of each line it wrote and the columns of the terminal now.
# Each line was cut to fit when it was drawn, so this is the line count, until a
# narrower window reflows a line onto two rows or more. Sets REPLY.
_shui_rows_drawn() {
  emulate -L zsh
  local -i cols=$1 rows=0 w
  shift
  for w in "$@"; do
    (( rows += w > 0 ? (w + cols - 1) / cols : 1 ))
  done
  REPLY=$rows
}

# Whether to animate, by the CLI design system's motion policy: NO_MOTION or
# REDUCE_MOTION set means no frames, only the final one. (Kept to the two
# variables: shui already draws frames to a pipe, and that is its own change.)
_shui_motion() {
  [[ -z "${NO_MOTION:-}" && -z "${REDUCE_MOTION:-}" ]]
}
