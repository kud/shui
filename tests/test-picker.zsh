#!/usr/bin/env zsh
#
# The grouped picker: `shui multiselect --columns=…` with --groups, --bind,
# --detail, --selected or --resume, driven through a real pseudo-terminal.
#
#   - group headers are drawn and the cursor steps over them
#   - a collapsed group is one line, opened and closed with tab; a done group
#     is one muted line of its ids until opened
#   - a --bind key hands back the key and the state, and --resume picks up there
#   - the --detail pane sits at the same row in every frame, inline and inside
#     `shui screen`, and the --footer line goes to the screen's footer bar
#   - a resize redraws the picker at the new size
#   - bad flags exit 1 before the terminal is touched
#
# Run: zsh tests/test-picker.zsh
#

SHUI_DIR="${0:A:h}/.."
source "${0:A:h}/_harness.zsh"

export SHUI_ICONS=ascii
export SHUI_THEME=plain
source "${SHUI_DIR}/shui.zsh"

_t_title "test-picker"

_CMD="${0:A:h}/support/picker-command.zsh"
_HIDE=$'\e[?25l'
_e=""

zmodload zsh/zpty zsh/zselect zsh/datetime

# _tty <rows> <cols> <scenario and flags> [<wait for> <then write>]…
# Sets _RAW, everything the terminal received, carriage returns removed. A
# write of @N waits N seconds first, then writes nothing.
_tty() {
  local rows=$1 cols=$2 scenario=$3
  shift 3
  _RAW=""
  zpty -b _t_pk "stty rows $rows cols $cols; ${_TTY_ENV:-} zsh -f $_CMD $scenario; print -r -- \"<<end \$?>>\""
  while (( $# )); do
    _tty_wait "$1" || _RAW+="<<timeout waiting for $1>>"
    if [[ "$2" == @* ]]; then
      _tty_wait "<<never>>" ${2#@}
    else
      zpty -w -n _t_pk "$2"
      _tty_wait "<<never>>" 0.15
    fi
    shift 2
  done
  _tty_wait "<<end" || _RAW+="<<timeout>>"
  zpty -d _t_pk
  _RAW="${_RAW//$'\r'/}"
}

_tty_wait() {
  local chunk
  local -F end=$(( EPOCHREALTIME + ${2:-10} ))
  while (( EPOCHREALTIME < end )); do
    while zpty -r -t _t_pk chunk 2>/dev/null; do _RAW+=$chunk; done
    [[ "$_RAW" == *"$1"* ]] && return 0
    zselect -t 2
  done
  return 1
}

# The frames drawn, split at every prompt line.
_frames() {
  local s="$1"
  _FRAMES=()
  while [[ "$s" == *"Rotate which?"* ]]; do
    s="${s#*Rotate which\?}"
    _FRAMES+=("${s%%Rotate which\?*}")
  done
}

# How many lines a frame draws before its pane rule.
_rows_to_rule() {
  local before="${1%%-----*}"
  local nl="${before//[^$'\n']/}"
  print -r -- ${#nl}
}

# ---------------------------------------------------------------------------
# 1. Groups and the cursor
# ---------------------------------------------------------------------------
_t_section "groups: headers, a collapsed group, a done group"

_tty 30 80 inline "$_HIDE" $'\n'
_frames "$_RAW"
assert_contains "an open group's header with its count" "Exposed 3" "$_RAW"
assert_contains "a collapsed group is one line with a hint" "Other values 2  tab to show" "$_RAW"
assert_contains "a done group is one line of its ids" "Done 2  D1 · D2" "$_RAW"
assert_not_contains "a collapsed group's rows are not drawn" "O1  " "${_FRAMES[1]}"
assert_contains "the column header" "Token" "$_RAW"
assert_contains "enter with nothing ticked: 0, nothing back" "<<rc=0>><<out=>>" "$_RAW"

_t_section "env cells: pills, columns still aligned"

# The column a provider starts at, on the line that names it.
_col_of() {
  setopt local_options extended_glob
  local -a lines=("${(@f)_RAW}")
  lines=("${(@M)lines:#*$1*}")
  local line="${lines[1]//$'\e'\[[0-9;?]#[a-zA-Z]/}"
  line="${line%%$1*}"
  print -r -- ${(m)#line}
}

_tty 30 80 inline "$_HIDE" $'\n'
assert_contains "no colour: the prod pill falls back to [prod]" "[prod]" "$_RAW"
assert_contains "no colour: a quiet pill falls back to [qa]" "[qa]" "$_RAW"
assert_eq "no colour: Stripe and Acme start in the same column" "$(_col_of Stripe)" "$(_col_of Acme)"

_TTY_ENV="SHUI_ICONS=nerd SHUI_THEME=default FORCE_COLOR=1 TERM=xterm-256color"
_tty 30 80 inline "$_HIDE" $'\n'
_TTY_ENV=""
_cl=$'\uE0B6' _cr=$'\uE0B4'
assert_contains "prod: an orange pill, rounded caps, bold black prod" \
  $'\e[38;5;208m'"${_cl}"$'\e[48;5;208m\e[1;38;5;16mprod\e[0m\e[38;5;208m'"${_cr}" "$_RAW"
# Off the cursor a pill drops its fill (spec v0.5.0: no solid pills on adjacent
# rows): {pill:} is muted text, padded by a space either end to the pill's width.
assert_contains "qa, off the cursor: muted text, no fill" $'\e[0m \e[38;5;247mqa\e[0m ' "$_RAW"
assert_not_contains "qa, off the cursor: no grey fill" $'\e[48;5;240m' "$_RAW"
assert_not_contains "no uppercase PROD block any more" "PROD" "$_RAW"
assert_eq "pills: each cap is one cell, Stripe and Acme still line up" "$(_col_of Stripe)" "$(_col_of Acme)"

_t_section "groups: the cursor skips headers"

# Down from the first row: up does nothing (the header above is no stop).
_tty 30 80 inline "$_HIDE" k "" ' ' "" $'\n'
assert_contains "the cursor starts on the first row, not the header" "<<out=E1>>" "$_RAW"

# Three rows down from E1 is past E3: the collapsed group's line, where space
# ticks nothing.
_tty 30 80 inline "$_HIDE" j "" j "" j "" ' ' "" $'\n'
assert_contains "space on a closed group ticks nothing" "<<rc=0>><<out=>>" "$_RAW"
_tty 30 80 inline "$_HIDE" j "" j "" j "" j "" k "" k "" ' ' "" $'\n'
assert_contains "up from the closed groups lands on the last open row" "<<out=E3>>" "$_RAW"
assert_contains "the cursor is drawn on a closed group" "> Other values 2" "$_RAW"

_t_section "groups: tab opens and closes"

_tty 30 80 inline "$_HIDE" $'\t' "" j "" j "" j "" ' ' "" $'\n'
assert_contains "tab from an open group opens the collapsed one" "Other values 2  tab to hide" "$_RAW"
assert_contains "its rows can be ticked" "<<out=O1>>" "$_RAW"

_tty 30 80 inline "$_HIDE" $'\t' "" j "" j "" j "" $'\t' "" ' ' "" $'\n'
assert_contains "tab inside it closes it, the cursor on its line" "<<rc=0>><<out=>>" "$_RAW"
_frames "$_RAW"
assert_contains "closed again: the hint is back" "Other values 2  tab to show" "${_FRAMES[-1]}"

_tty 30 80 inline "$_HIDE" G "" $'\t' "" j "" ' ' "" $'\n'
assert_contains "a done group opens from its own line" "<<out=D2>>" "$_RAW"

_tty 30 80 inline "$_HIDE" a "" $'\n'
assert_contains "a ticks the cursor's group only" "<<out=E1,E2,E3>>" "$_RAW"

# ---------------------------------------------------------------------------
# 2. --bind and --resume
# ---------------------------------------------------------------------------
_t_section "--bind: the key comes back with the state"

_tty 30 80 resume "$_HIDE" j "" ' ' "" $'\t' "" v "<<ids=" @0.5 "" j "" ' ' "" $'\n'
assert_contains "a bound key exits 3" "<<rc=3>>" "$_RAW"
assert_contains "the state: key, cursor id, open groups, top" "<<state=v|E2|2|1>>" "$_RAW"
assert_contains "the ticked ids follow it" "<<ids=E2>>" "$_RAW"
assert_contains "--resume and --selected: the cursor, the ticks and the open group are back" \
  "<<rc=0>><<out=E2,E3>>" "$_RAW"

_tty 20 60 plain "$_HIDE" j "" x
assert_contains "--bind without groups, a column list of one plain group" "<<rc=3>><<out=x|E2|" "$_RAW"
assert_not_contains "no group headers without --groups" "Exposed" "$_RAW"

_tty 30 80 "inline --bind=tab" "$_HIDE" $'\t'
assert_contains "a bound tab beats the group toggle, named tab" "<<rc=3>><<out=tab" "$_RAW"

# ---------------------------------------------------------------------------
# 3. The detail pane and the footer
# ---------------------------------------------------------------------------
_t_section "--detail inline: a pane that never moves"

_tty 30 80 inline "$_HIDE" j "" $'\t' "" j "" j "" $'\n'
_frames "$_RAW"
assert_contains "the pane shows the cursor row's detail" "detail of E1" "${_FRAMES[1]}"
assert_contains "and follows the cursor" "detail of E2" "${_FRAMES[2]}"
assert_contains "every line of it" "second line of E2" "${_FRAMES[2]}"
_r1=$(_rows_to_rule "${_FRAMES[1]}")
_same=1
for _f in "${_FRAMES[@]}"; do [[ "$(_rows_to_rule "$_f")" == "$_r1" ]] || _same=0; done
assert_eq "the rule sits at the same row in every frame, a group opened or not" 1 $_same
assert_contains "inline, the footer line is drawn under the pane" "enter rotate 0" "$_RAW"

_t_section "--detail and --footer inside shui screen"

_tty 24 80 screen "$_HIDE" ' ' "" j "" j "" $'\t' "" $'\n'
_frames "$_RAW"
assert_contains "each frame starts on the body's first row" $'\e[3;1H' "$_RAW"
_r1=$(_rows_to_rule "${_FRAMES[1]}")
_same=1
for _f in "${_FRAMES[@]}"; do [[ "$(_rows_to_rule "$_f")" == "$_r1" ]] || _same=0; done
assert_eq "the pane is pinned: same row in every frame" 1 $_same
assert_eq "it sits at the bottom of the body: 14 rows down, its last line on the body's last but one" 14 "$_r1"
assert_contains "the live count goes to the screen's footer bar" $'\e[24;1H' "$_RAW"
assert_contains "the footer bar carries it" "enter rotate 1" "$(strip_ansi "$_RAW")"
assert_contains "the picker returns inside the screen" "<<rc=0>><<out=E1>>" "$_RAW"
assert_not_contains "no key hint line inside the screen: the bar has the keys" "space toggle" "$_RAW"

# ---------------------------------------------------------------------------
# 4. Resize
# ---------------------------------------------------------------------------
_t_section "resize"

_tty 30 80 resize "$_HIDE" @1.2 "" $'\n'
_frames "$_RAW"
assert_eq "inline: redrawn without a key" 1 $(( ${#_FRAMES} >= 2 ))
assert_contains "inline: the rule fits the new width" "  ${(l:47::-:)_e}"$'\n' "${_FRAMES[-1]}"
assert_not_contains "inline: no rule as wide as the old one" "${(l:60::-:)_e}" "${_FRAMES[-1]}"

_tty 30 80 "resize --screen" "$_HIDE" @1.2 "" $'\n'
_frames "$_RAW"
assert_eq "screen: redrawn without a key" 1 $(( ${#_FRAMES} >= 2 ))
assert_contains "screen: the rule fits the new width" "  ${(l:47::-:)_e}"$'\n' "${_FRAMES[-1]}"
assert_contains "screen: the body is emptied first" $'\e[3;1H\e[2K' "$_RAW"

# ---------------------------------------------------------------------------
# 5. Bad flags
# ---------------------------------------------------------------------------
_t_section "bad flags exit 1 before the terminal is touched"

_bad() { zsh -fc "source '${SHUI_DIR}/shui.zsh'; $1; shui multiselect $2 P a b 2>&1; print -r -- \"rc=\$?\""; }
for _case in \
  "|--groups=g|need --columns" \
  "g=(open:x)|--columns=l:9:0 --groups=g|has 1 elements for 2 rows" \
  "g=(wide:x open:x)|--columns=l:9:0 --groups=g|is not open:, collapsed: or done:" \
  "g=x|--columns=l:9:0 --groups=g|is not an array" \
  "|--columns=l:9:0 --detail=nope|--detail: no function named" \
  "|--columns=l:9:0 --detail-height=0|is not a positive number" \
  "|--columns=l:9:0 --selected=1x|is not a variable name"; do
  _parts=("${(@s:|:)_case}")
  _out=$(_bad "${_parts[1]}" "${_parts[2]}")
  assert_contains "${_parts[2]}: exits 1" "rc=1" "$_out"
  assert_contains "${_parts[2]}: says why" "${_parts[3]}" "$_out"
done

_t_results
