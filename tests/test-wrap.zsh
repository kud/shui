#!/usr/bin/env zsh
#
# Prose that meets the terminal's edge breaks at a word and hangs under its own
# first word; a pipe is never wrapped. The helper first, then the messages that
# use it, on a real pseudo-terminal of a chosen width.
#
# Run: zsh tests/test-wrap.zsh
#

SHUI_DIR="${0:A:h}/.."
source "${0:A:h}/_harness.zsh"

export SHUI_ICONS=ascii
export SHUI_THEME=plain
source "${SHUI_DIR}/shui.zsh"

_t_title "test-wrap"

# ---------------------------------------------------------------------------
_t_section "_shui_wrap_hang"
# ---------------------------------------------------------------------------

_hang() { local -a reply; _shui_wrap_hang "$@"; print -r -- "${(j:|:)reply}"; }

text="What is safe, what is at risk, and what a wipe would take."
assert_eq "no width, no wrap"           "  $text" "$(_hang 0 '  ' "$text")"
assert_eq "a line that fits is itself"  "  $text" "$(_hang 80 '  ' "$text")"
assert_eq "breaks at a word, hangs under the first" \
  "  What is safe, what is at risk, and what a|  wipe would take." "$(_hang 45 '  ' "$text")"
assert_eq "the prefix is counted in columns, escapes left out" \
  $'\e[33m!\e[0m What is safe, what is at risk,|  and what a wipe would take.' \
  "$(_hang 32 $'\e[33m!\e[0m ' "$text")"
assert_eq "no room worth wrapping into: left whole" \
  "            $text" "$(_hang 24 '            ' "$text")"
assert_eq "a backslash is the caller's own layout: left whole" \
  '  one\ntwo three four five six seven eight nine ten' \
  "$(_hang 20 '  ' 'one\ntwo three four five six seven eight nine ten')"

# A detector that cannot fail is not a test: the same call does wrap once the
# backslash goes.
assert_contains "and wraps without it" "|" "$(_hang 20 '  ' 'one two three four five six seven eight nine ten')"

# ---------------------------------------------------------------------------
_t_section "on a terminal"
# ---------------------------------------------------------------------------

zmodload zsh/zpty zsh/zselect

# Runs $2 on a pseudo-terminal $1 columns wide. Sets _PTY to what it drew,
# carriage returns removed, up to the end marker.
_pty() {
  local cols=$1 code=$2 chunk fd
  local -F end=$(( EPOCHREALTIME + 10 ))
  _PTY=""
  zpty -b _t_pty "stty rows 24 cols $cols; $code; print -r -- '<<end>>'"
  fd=$REPLY
  while (( EPOCHREALTIME < end )) && [[ "$_PTY" != *"<<end>>"* ]]; do
    zselect -t 5 -r $fd 2>/dev/null
    while zpty -r -t _t_pty chunk 2>/dev/null; do _PTY+=$chunk; done
  done
  zpty -d _t_pty
  _PTY="${${_PTY//$'\r'/}%%"<<end>>"*}"
}

_pty 45 "shui muted '  $text'"
assert_eq "muted keeps the caller's margin on the line it wraps to" \
  "  What is safe, what is at risk, and what a
  wipe would take." "${_PTY%$'\n'}"

_pty 120 "shui muted '  $text'"
assert_eq "muted on a wide terminal is one line" "  $text" "${_PTY%$'\n'}"

_pty 32 "shui warning '$text'"
assert_eq "a message hangs under its first word, past the icon" \
  "! What is safe, what is at risk,
  and what a wipe would take." "${_PTY%$'\n'}"

_pty 32 "shui message warning '$text'"
assert_eq "the message form wraps the same way" \
  "! What is safe, what is at risk,
  and what a wipe would take." "${_PTY%$'\n'}"

_pty 32 "shui muted '  $text' | cat"
assert_eq "a pipe is never wrapped, whatever the terminal behind it" \
  "  $text" "${_PTY%$'\n'}"

_pty 45 "shui row --tag-width=1 --name-width=14 warning ! 'Git identity' missing --fix='run: acme identity'"
assert_eq "row asks the terminal for its width" \
  "  ! Git identity   missing
    -> run: acme identity" "${_PTY%$'\n'}"

_t_results
