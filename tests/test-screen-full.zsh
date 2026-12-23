#!/usr/bin/env zsh
#
# The full screen (`shui screen enter|frame|clear|tick|receipt|leave|active`)
# and the prod badge.
#
#   - however the script ends (exit 1, ctrl-c at a key, ctrl-c in a timeline
#     step, TERM), the terminal is back on the main screen: no ?1049h left on,
#     the cursor shown, the scroll region reset, rmcup sent once
#   - the receipt lands in the main buffer, after the screen is left
#   - a resize while waiting on a key redraws the frame at the new size
#   - SHUI_NO_SCREEN=1 and no terminal keep everything inline
#   - the older `shui screen <title> -- <command>` still runs
#
# Run: zsh tests/test-screen-full.zsh
#

SHUI_DIR="${0:A:h}/.."
source "${0:A:h}/_harness.zsh"

export SHUI_ICONS=ascii
export SHUI_THEME=plain
source "${SHUI_DIR}/shui.zsh"

_t_title "test-screen-full"

_CMD="${0:A:h}/support/screen-command.zsh"
_SMCUP=$'\e[?1049h'
_RMCUP=$'\e[?1049l'

# ---------------------------------------------------------------------------
# The pseudo-terminal driver
# ---------------------------------------------------------------------------
zmodload zsh/zpty zsh/zselect zsh/datetime

# _tty <rows> <cols> <env> <scenario> [<wait for> <then write>]…
# Runs the scenario as its own zsh on a pseudo-terminal. Sets _RAW (every byte
# the terminal received, carriage returns removed) and _CODE (its exit status).
# A write of @TERM sends TERM to the scenario instead of typing.
_tty() {
  local rows=$1 cols=$2 env=$3 scenario=$4
  shift 4
  _RAW="" _CODE=""
  zpty -b _t_sc "trap : INT; stty rows $rows cols $cols; env $env zsh -f $_CMD $scenario; print -r -- \"<<end \$?>>\""
  while (( $# )); do
    _tty_wait "$1" || _RAW+="<<timeout waiting for $1>>"
    if [[ "$2" == @TERM ]]; then
      kill -TERM ${${_RAW##*<<pid }%%>>*}
    else
      zpty -w -n _t_sc "$2"
    fi
    shift 2
  done
  _tty_wait "<<end" || _RAW+="<<timeout>>"
  zpty -d _t_sc
  _RAW="${_RAW//$'\r'/}"
  _CODE="${${_RAW##*<<end }%%>>*}"
  _RAW="${${_RAW%%<<end*}#*<<pid *>>$'\n'}"
}

_tty_wait() {
  local chunk
  local -F end=$(( EPOCHREALTIME + 10 ))
  while (( EPOCHREALTIME < end )); do
    while zpty -r -t _t_sc chunk 2>/dev/null; do _RAW+=$chunk; done
    [[ "$_RAW" == *"$1"* ]] && return 0
    zselect -t 2
  done
  return 1
}

# Everything the terminal received after the last <needle>; all of it when the
# needle never came.
_after_last() { print -r -- "${2##*"$1"}"; }

# The checks every ending shares: the main screen back, once, and clean.
_assert_clean() {
  local what="$1" tail
  assert_contains "$what: entered the alternate screen" "$_SMCUP" "$_RAW"
  assert_contains "$what: left it" "$_RMCUP" "$_RAW"
  tail=$(_after_last "$_SMCUP" "$_RAW")
  assert_contains "$what: rmcup after the last smcup" "$_RMCUP" "$tail"
  local stripped="${_RAW//$_RMCUP/}"
  assert_eq "$what: rmcup sent once" 1 $(( (${#_RAW} - ${#stripped}) / ${#_RMCUP} ))
  tail=$(_after_last $'\e[3;' "$_RAW")
  assert_contains "$what: scroll region reset after the last one set" $'\e[r' "$tail"
  tail=$(_after_last $'\e[?25l' "$_RAW")
  assert_contains "$what: cursor shown" $'\e[?25h' "$tail"
  tail=$(_after_last "$_RMCUP" "$_RAW")
  assert_contains "$what: receipt in the main buffer" "receipt: kept" "$tail"
}

# ---------------------------------------------------------------------------
# 1. exit 1 from inside a function
# ---------------------------------------------------------------------------
_t_section "exit 1"

_tty 12 60 "" exit
_assert_clean "exit 1"
assert_eq "exit 1: the script's own status" 1 "$_CODE"
assert_contains "exit 1: the body is printed inside the region" $'\e[3;10r\e[3;1Hin the body' "$_RAW"
assert_contains "exit 1: the title bar" "Rotate secrets" "$_RAW"
assert_contains "exit 1: the right side of the top bar" "1 pick · 2 rotate" "$(strip_ansi "$_RAW")"
assert_contains "exit 1: the footer on the last row" $'\e[12;1H' "$_RAW"

# ---------------------------------------------------------------------------
# 2. ctrl-c while waiting on a key
# ---------------------------------------------------------------------------
_t_section "ctrl-c at a key"

_tty 12 60 "" read "<<ready>>" $'\x03'
_assert_clean "ctrl-c"
assert_eq "ctrl-c: 130" 130 "$_CODE"

_t_section "a key, then leave by hand"

_tty 12 60 "" read "<<ready>>" "x"
_assert_clean "leave"
assert_eq "leave: 0" 0 "$_CODE"
assert_contains "leave: the key arrived" "key: x" "$_RAW"
_tail=$(_after_last "$_RMCUP" "$_RAW")
assert_contains "leave: the receipt comes before what follows" "receipt: kept"$'\n'"after leave" "$_tail"

# ---------------------------------------------------------------------------
# 3. a resize while waiting on a key
# ---------------------------------------------------------------------------
_t_section "resize mid-read"

_tty 12 60 "" resize "<<ready>>" "" $'\e[3;18r' "q"
_assert_clean "resize"
assert_eq "resize: 0" 0 "$_CODE"
_tail=$(_after_last "<<ready>>" "$_RAW")
assert_contains "resize: the body region follows the new height" $'\e[3;18r' "$_tail"
assert_contains "resize: the footer moves to the new last row" $'\e[20;1H' "$_tail"
assert_contains "resize: the cursor is kept across the redraw" $'\e7' "$_tail"
assert_contains "resize: and put back" $'\e8' "$_tail"

# ---------------------------------------------------------------------------
# 4. ctrl-c in a timeline step: the timeline's trap, then the screen's
# ---------------------------------------------------------------------------
_t_section "ctrl-c in a timeline step"

_tty 14 60 "" timeline "<<ready>>" "" "running" $'\x03'
_assert_clean "timeline"
assert_eq "timeline: 130" 130 "$_CODE"
_head="${_RAW%%$_RMCUP*}"
assert_contains "timeline: the rail closed inside the screen" "Interrupted." "$_head"
_tail=$(_after_last "$_RMCUP" "$_RAW")
assert_not_contains "timeline: nothing of the rail after leaving" "Interrupted." "$_tail"

# ---------------------------------------------------------------------------
# 5. TERM
# ---------------------------------------------------------------------------
_t_section "TERM"

_tty 12 60 "" term "<<ready>>" @TERM
_assert_clean "TERM"
assert_eq "TERM: 143" 143 "$_CODE"

# ---------------------------------------------------------------------------
# 6. the caller's own INT trap
# ---------------------------------------------------------------------------
_t_section "the caller's INT trap"

_tty 12 60 "" nested "<<ready>>" $'\x03'
_assert_clean "caller trap"
_tail=$(_after_last "$_RMCUP" "$_RAW")
assert_contains "caller trap: still runs, on the main screen" "caller trap ran" "$_tail"

_t_section "a list in a subshell"

# 10 rows: the body is rows 3 to 8, six rows, two of them taken by <<ready>>
# and the list's heading. The list must never climb past the body's top.
_tty 10 40 "" radio "of 16" j "of 16" j "of 16" $'\n'
_assert_clean "radio"
_tail=$(_after_last "$_RMCUP" "$_RAW")
assert_contains "radio: the pick reaches the receipt" "picked c" "$_tail"
_climbs=(${(f)"$(print -r -- "$_RAW" | grep -o $'\e\[[0-9]*A' | tr -dc '0-9\n')"})
_max=0; for _c in $_climbs; do (( _c > _max )) && _max=$_c; done
assert_eq "radio: the list was sized to the body (climbs of 3)" 3 "$_max"
assert_not_contains "radio: no erase reaching the footer" $'\e[J' "$_RAW"

_t_section "receipt --clear"

_tty 12 60 "" current "<<ready>>" $'\x03'
assert_eq "current: 130" 130 "$_CODE"
_tail=$(_after_last "$_RMCUP" "$_RAW")
assert_contains "current: the latest receipt, in order" "receipt: 2 of 3"$'\n'"receipt: next line" "$_tail"
assert_not_contains "current: the earlier ones cleared" "receipt: kept" "$_tail"
assert_not_contains "current: the earlier ones cleared, all of them" "1 of 3" "$_tail"

# ---------------------------------------------------------------------------
# 7. inline: SHUI_NO_SCREEN=1, and no terminal
# ---------------------------------------------------------------------------
_t_section "SHUI_NO_SCREEN=1"

_tty 12 60 "SHUI_NO_SCREEN=1" inline
assert_eq "no screen: 0" 0 "$_CODE"
assert_not_contains "no screen: no smcup" "$_SMCUP" "$_RAW"
assert_not_contains "no screen: no scroll region" $'\e[3;' "$_RAW"
assert_eq "no screen: body, receipt and the rest, in order" \
  "in the body"$'\n'"receipt: kept"$'\n'"after leave"$'\n' "$_RAW"

_t_section "no terminal"

_out=$(zsh -f "$_CMD" inline 2>&1)
assert_eq "piped: everything inline, nothing else" \
  "in the body"$'\n'"receipt: kept"$'\n'"after leave" "$_out"

_t_section "TERM=dumb"

_tty 12 60 "TERM=dumb" inline
assert_not_contains "dumb: no smcup" "$_SMCUP" "$_RAW"

# ---------------------------------------------------------------------------
# 8. in-process: dispatch, helpers
# ---------------------------------------------------------------------------
_t_section "dispatch"

_out=$(shui screen "Build" -- print -r -- ran)
assert_contains "the older form still runs its command" "ran" "$_out"
assert_contains "the older form still draws its heading" "Build" "$_out"
_out=$(shui screen enter -- print -r -- ran)
assert_contains "a title spelled 'enter' before -- is still the older form" "ran" "$_out"
shui screen bogus 2>/dev/null
assert_eq "an unknown word is a title without --, as before" 0 $?
_out=$(_shui_screen_cmd nope 2>&1)
assert_contains "the subcommand table names its words" "enter|frame|clear|tick|receipt|leave|active" "$_out"
_out=$(shui screen enter --colour=red 2>&1)
assert_contains "an unknown option is named" "--colour=red" "$_out"
shui screen active
assert_eq "active: 1 with no screen up" 1 $?
_out=$(shui screen receipt -- "-n")
assert_eq "receipt with no screen: printed now, -- honoured" "-n" "$_out"
_out=$(shui screen receipt --clear)
assert_eq "receipt --clear with no screen: nothing printed" "" "$_out"
_out=$(shui screen receipt --clear -- "--clear")
assert_eq "receipt --clear with no screen: the lines printed now, -- honoured" "--clear" "$_out"

_t_section "tick, with no size to read"

_out=$( stty() { return 1 }; _SHUI_SCREEN_ON=1 _SHUI_SCREEN_LEVEL=$ZSH_SUBSHELL _SHUI_SCREEN_FD=1 _SHUI_SCREEN_ROWS=40 _SHUI_SCREEN_COLS=120; _shui_screen_tick; print -r -- "rows $_SHUI_SCREEN_ROWS cols $_SHUI_SCREEN_COLS" )
assert_eq "tick: a size it cannot read is no resize, nothing redrawn" "rows 40 cols 120" "$_out"

_t_section "erase below"

_out=$(_shui_erase_below)
assert_eq "no screen: a plain erase-below" $'\e[J' "$_out"

_t_section "layout"

_lay() { local -a reply; _SHUI_SCREEN_ROWS=$1; _shui_screen_layout; print -r -- "${reply[*]}"; }
assert_eq "24 rows: body 3..22 between the bars" "3 22 1" "$(_lay 24)"
assert_eq "6 rows: the smallest window with bars" "3 4 1" "$(_lay 6)"
assert_eq "5 rows: no bars, the window is body" "1 5 0" "$(_lay 5)"
_SHUI_SCREEN_ROWS=0

# ---------------------------------------------------------------------------
# 9. the prod badge
# ---------------------------------------------------------------------------
_t_section "badge prod"

_out=$(TERM=xterm-256color FORCE_COLOR=1 SHUI_THEME=default zsh -fc "source ${SHUI_DIR}/shui.zsh; shui badge prod")
assert_eq "bold fixed black 16 on 208, uppercase, padded" $'\e[48;5;208m\e[1;38;5;16m PROD \e[0m' "$_out"
_out=$(TERM=xterm FORCE_COLOR=1 SHUI_THEME=default zsh -fc "source ${SHUI_DIR}/shui.zsh; shui badge prod")
assert_eq "16 colours: yellow stands in for orange" $'\e[43m\e[1;30m PROD \e[0m' "$_out"
_out=$(FORCE_COLOR=1 SHUI_THEME=default zsh -fc "source ${SHUI_DIR}/shui.zsh; shui badge prod live")
assert_contains "the text is uppercased" " LIVE " "$_out"
_out=$(FORCE_COLOR=1 zsh -fc "source ${SHUI_DIR}/shui.zsh; shui badge prod")
assert_eq "plain theme: no colour, so [PROD]" "[PROD]" "$_out"
_out=$(NO_COLOR=1 zsh -fc "unset FORCE_COLOR; source ${SHUI_DIR}/shui.zsh; shui badge prod")
assert_eq "NO_COLOR: [PROD]" "[PROD]" "$_out"
_out=$(NO_COLOR=1 zsh -fc "unset FORCE_COLOR; source ${SHUI_DIR}/shui.zsh; shui badge success staging")
assert_eq "NO_COLOR: other badges keep their case" "[staging]" "$_out"

_t_results
