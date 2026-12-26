#!/usr/bin/env zsh
#
# timeline, against the fixtures it shares with the Node kit
# (tests/fixtures/timeline, contract in docs/timeline.mdx): every scenario runs as
# a real process, in a pseudo-terminal of a chosen width and through a pipe.
#
# Run: zsh tests/test-timeline.zsh
#

SHUI_DIR="${0:A:h}/.."
source "${0:A:h}/_harness.zsh"

# The harness forces colour; here each case says whether it wants it.
unset FORCE_COLOR NO_COLOR SHUI_QUIET SHUI_THEME ITERM_SESSION_ID
export SHUI_ICONS=unicode TERM=xterm-256color

zmodload zsh/zpty zsh/zselect zsh/datetime

_FIXTURES="${0:A:h}/fixtures/timeline"
_COMMAND="${0:A:h}/support/timeline-command.zsh"
_TMP=$(mktemp -d)

# Nothing here may reach a browser, a dialog or GitHub: a fake that logs its call
# comes first on PATH, and the last section checks the log is empty.
mkdir "$_TMP/bin"
for _name in open xdg-open osascript gh; do
  print -r -- $'#!/bin/sh\necho "$0 $*" >>'"'$_TMP/calls'" >| "$_TMP/bin/$_name"
  chmod +x "$_TMP/bin/$_name"
done
export PATH="$_TMP/bin:$PATH"
export TREE="$_TMP/tree"

_t_title "test-timeline"

# ---------------------------------------------------------------------------
# A pseudo-terminal, and the screen a person would be left with
# ---------------------------------------------------------------------------

# _tty <cols> <environment and command> [<wait for> <keys>]… — sets _RAW (every
# byte received), _SCREEN (what is left on screen) and _CODE. A key
# written as <now>key starts the clock _TOOK is read from; one written as
# <snap>key first keeps the screen as it is then in _SNAP.
_tty() {
  local cols=$1 code=$2 chunk
  shift 2
  _RAW="" _CODE=""
  zpty -b _t_tl "trap : INT; stty rows 40 cols $cols; env $code; print -r -- \"<<end \$?>>\""
  # The wrapper shares the terminal, so ctrl-c must not kill it as well.
  while (( $# )); do
    _tty_wait "$1" || _RAW+="<<timeout waiting for $1>>"
    [[ "$2" == "<now>"* ]] && _start=$EPOCHREALTIME
    if [[ "$2" == "<snap>"* ]]; then
      # What is on screen now, once the drawing has settled.
      zselect -t 30
      while zpty -r -t _t_tl chunk 2>/dev/null; do _RAW+=$chunk; done
      _screen $cols "$_RAW"
      _SNAP="$_SCREEN"
    fi
    zpty -w -n _t_tl "${${2#<now>}#<snap>}"
    shift 2
  done
  _tty_wait "<<end" || _RAW+="<<timeout>>"
  _TOOK=$(( EPOCHREALTIME - ${_start:-0} ))
  zpty -d _t_tl
  _CODE="${${_RAW##*<<end }%%>>*}"
  _RAW="${_RAW%%<<end*}"
  _screen $cols "$_RAW"
}

_tty_wait() {
  local chunk
  local -F end=$(( EPOCHREALTIME + 10 ))
  while (( EPOCHREALTIME < end )); do
    while zpty -r -t _t_tl chunk 2>/dev/null; do _RAW+=$chunk; done
    [[ "$_RAW" == *"$1"* ]] && return 0
    zselect -t 2
  done
  return 1
}

# Plays bytes onto a grid <cols> wide, with the deferred wrap real terminals do,
# and leaves the result in _SCREEN, trailing spaces trimmed. Knows exactly the
# sequences timeline sends; anything else shows up as <<unknown>>.
_screen() {
  emulate -L zsh
  setopt extended_glob
  local -i cols=$1 row=1 col=1 w n i
  local s="$2" ch line
  local -A cell
  local -i last=1
  while [[ -n "$s" ]]; do
    case "$s" in
      $'\e['[0-9\;]#m*)  s="${s#$'\e['[0-9;]#m}"; continue ;;
      $'\e['[0-9]#A*)    n=${${${s#$'\e['}%%A*}:-1}; (( row -= n )); s="${s#*A}"; continue ;;
      $'\e['[0-9]#C*)    n=${${s#$'\e['}%%C*}; (( col += n )); s="${s#*C}"; continue ;;
      $'\e[J'*)
        for (( i = col; i <= cols; i++ )); do unset "cell[$row,$i]"; done
        for (( n = row + 1; n <= last; n++ )); do
          for (( i = 1; i <= cols; i++ )); do unset "cell[$n,$i]"; done
        done
        s="${s#$'\e[J'}"; continue ;;
    esac
    if [[ "$s" == $'\e[K'* ]]; then
      for (( i = col; i <= cols; i++ )); do unset "cell[$row,$i]"; done
      s="${s#$'\e[K'}"
      continue
    fi
    ch="${s[1]}" s="${s[2,-1]}"
    case "$ch" in
      $'\r') col=1 ;;
      $'\n') (( row++ )) ;;
      $'\e') cell[$row,$col]="<<unknown>>"; (( col++ )) ;;
      *)
        w=${(m)#ch}
        if (( col + w - 1 > cols )); then (( row++ )); col=1; fi
        cell[$row,$col]="$ch"
        (( w == 2 )) && cell[$row,$(( col + 1 ))]=$'\0'
        (( col += w )) ;;
    esac
    (( row > last )) && last=$row
  done
  _SCREEN=""
  for (( n = 1; n <= last; n++ )); do
    line=""
    for (( i = 1; i <= cols; i++ )); do line+="${cell[$n,$i]- }"; done
    line="${line//$'\0'/}"
    _SCREEN+="${line%% #}"$'\n'
  done
  _SCREEN="${_SCREEN%%$'\n'#}"
}

_fixture() { print -r -- "$(<$_FIXTURES/$1.txt)" }

_wider_than() {
  local line
  local -i n=0
  for line in "${(@f)2}"; do (( ${(m)#line} > $1 )) && (( n++ )); done
  print $n
}

_ASK="(y/N)"
_ETX=$'\x03'

# ---------------------------------------------------------------------------
_t_section "fixtures, in a terminal of 40, 60, 80 and 120 columns"
# ---------------------------------------------------------------------------

for _w in 40 60 80 120; do
  _tty $_w "zsh $_COMMAND release" "$_ASK" y
  assert_eq "normal at $_w" "$(_fixture normal)" "$_SCREEN"
  assert_eq "normal at $_w: exit" 0 "$_CODE"

  _tty $_w "zsh $_COMMAND release" "$_ASK" n
  assert_eq "declined with n at $_w" "$(_fixture declined)" "$_SCREEN"
  assert_eq "declined at $_w: exit" 0 "$_CODE"

  _tty $_w "LC_ALL=C SHUI_ICONS=ascii zsh $_COMMAND release" "$_ASK" y
  assert_eq "ascii at $_w" "$(_fixture ascii)" "$_SCREEN"

  _tty $_w "BUILD=slow zsh $_COMMAND release" "m    Build" "$_ETX"
  assert_eq "interrupted step at $_w" "$(_fixture interrupted-step)" "${_SCREEN//^C/}"
  assert_eq "interrupted step at $_w: exit" 130 "$_CODE"

  _tty $_w "BUILD=fail zsh $_COMMAND release"
  _want="$(_fixture failed)"
  (( _w > 40 )) && _want="${_want/missing$'\n'│             export/missing export}"
  assert_eq "failed at $_w" "$_want" "$_SCREEN"
  assert_eq "failed at $_w: exit" 1 "$_CODE"

  _tty $_w "zsh $_COMMAND release" "$_ASK" "$_ETX"
  assert_eq "interrupted question at $_w" "$(_fixture interrupted-question)" "$_SCREEN"
  assert_eq "interrupted question at $_w: exit" 130 "$_CODE"

  _tty $_w "zsh $_COMMAND commit"
  _raw_line="hook: lint passed, 12 files checked, nothing to fix"
  # The terminal folds the raw output line; the fixture holds it unfolded.
  _got="$_SCREEN"
  if (( _w == 40 )); then
    assert_contains "notes at 40: raw output is the program's own bytes" $'\n'"$_raw_line"$'\r' "$_RAW"
    _got="${_got/${_raw_line[1,40]}$'\n'${_raw_line[41,-1]}/$_raw_line}"
    assert_eq "notes at 40" "$(_fixture notes)" "$_got"
  else
    assert_eq "notes at $_w: no line too wide" 0 "$(_wider_than $_w "$_SCREEN")"
    assert_contains "notes at $_w: raw output untouched" $'\n'"$_raw_line"$'\n' "$_got"
  fi
done

_tty 54 "zsh $_COMMAND commit"
assert_eq "notes at 54 line up with the steps" "$(_fixture notes-aligned)" "$_SCREEN"
_tty 53 "zsh $_COMMAND commit"
assert_contains "at 53 they do not" $'\n'"│  feat(parser)" "$_SCREEN"
_tty 80 "CHECK=fail zsh $_COMMAND release"
assert_eq "failed early" "$(_fixture failed-early)" "$_SCREEN"
_tty 80 "SHUI_ICONS=nerd zsh $_COMMAND release" "$_ASK" y
assert_eq "Nerd Font icons stay out of it" "$(_fixture normal)" "$_SCREEN"

# ---------------------------------------------------------------------------
_t_section "fixtures, through a pipe"
# ---------------------------------------------------------------------------

_out=$(zsh $_COMMAND release </dev/null); _code=$?
assert_eq "piped, byte for byte" "$(_fixture piped)" "$_out"
assert_eq "piped: exit" 0 $_code
_out=$(BUILD=fail zsh $_COMMAND release </dev/null); _code=$?
assert_eq "piped failure is not wrapped" \
  "${$(_fixture failed)/missing$'\n'│             export/missing export}" "$_out"
assert_eq "piped failure: exit" 1 $_code
assert_not_contains "no escape in a pipe" $'\e' "$_out"
assert_not_contains "no carriage return in a pipe" $'\r' "$_out"
_out=$(yes | zsh $_COMMAND release)
assert_eq "a yes on stdin answers nothing" "$(_fixture piped)" "$_out"

# ---------------------------------------------------------------------------
_t_section "asking"
# ---------------------------------------------------------------------------

_tty 80 "zsh $_COMMAND release" "$_ASK" $'\r'
assert_eq "Enter means no" "$(_fixture declined)" "$_SCREEN"
_tty 80 "ENTER=y zsh $_COMMAND release" "(Y/n)" $'\r'
assert_eq "Enter means yes when the command says so" "$(_fixture normal)" "$_SCREEN"
_tty 80 "ENTER=y zsh $_COMMAND release" "(Y/n)" $'\x04'
assert_eq "closed input is a no, even then" "$(_fixture declined)" "$_SCREEN"
_tty 80 "ENTER=y zsh $_COMMAND release" "(Y/n)" "$_ETX"
assert_eq "ctrl-c too" 130 "$_CODE"
_tty 80 "zsh $_COMMAND release" "$_ASK" $'x \e[A\eyY'
assert_eq "other keys, arrows and alt-y do nothing; Y answers" "$(_fixture normal)" "$_SCREEN"
_tty 80 "WAIT_FOR_TYPEAHEAD=1 ENTER=y zsh $_COMMAND release" "Release" $'yy\r' "(Y/n)" n
assert_contains "keys typed before the question do not answer it" "Publish 1.4.0? no" "$_SCREEN"
assert_eq "pre-prompt typeahead: exit" 0 "$_CODE"

mkdir $_TMP/nostty
print -r -- $'#!/bin/sh\n[ "$1" = -g ] && exit 1\nexec '"$(whence -p stty)"$' "$@"' >| $_TMP/nostty/stty
chmod +x $_TMP/nostty/stty
_tty 80 "PATH=$_TMP/nostty:\$PATH ENTER=y zsh $_COMMAND release"
assert_eq "an error is not the person's no" "$(_fixture could-not-ask)" "$_SCREEN"

# ---------------------------------------------------------------------------
_t_section "ctrl-c"
# ---------------------------------------------------------------------------

# A zombie is gone: killed, waiting only for a parent to collect it. Where pid 1
# reaps nothing (a container), an orphan stays one, and kill -0 still finds it.
_alive() {
  local pid st n=0
  for pid in $(<$TREE); do
    st=$(ps -o stat= -p $pid 2>/dev/null)
    [[ -n ${st// /} && ${st// /} != Z* ]] && (( n++ ))
  done
  print $n
}

: >| $TREE
_tty 80 "BUILD=slow zsh $_COMMAND release" "m    Build" ""  "m    Build" "$_ETX"
assert_eq "the step recorded its processes" 2 "${#${(f)$(<$TREE)}}"
assert_eq "the step's command and its child are gone" 0 "$(_alive)"
_tty 80 "BUILD=slow HOOK=0 zsh $_COMMAND release" "m    Build" "$_ETX"
assert_contains "no hook: a plain ending" "✗  stopped    Interrupted." "$_SCREEN"
_tty 80 "BUILD=slow OLD_TRAP=theirs zsh $_COMMAND release" "m    Build" "$_ETX"
assert_contains "the caller's earlier trap still runs, after the rail" \
  $'Nothing was published.\ntheirs' "$_SCREEN"
assert_eq "and the exit is still 130" 130 "$_CODE"
assert_not_contains "the cursor is never hidden, so never lost" $'\e[?25l' "$_RAW"

: >| $TREE
_tty 80 "zsh $_COMMAND stubborn" "m    Build" "" "m    Build" "$_ETX"
assert_eq "a command that ignores TERM is killed" 0 "$(_alive)"
: >| $TREE
_tty 80 "zsh $_COMMAND stubborn" "m    Build" "" "m    Build" "$_ETX" "interrupted" "<now>$_ETX"
assert_eq "a second ctrl-c does not wait for it" 1 "$(( _TOOK < 0.6 ))"
kill -KILL $(<$TREE) 2>/dev/null
_tty 80 "CLEANUP=3 BUILD=slow zsh $_COMMAND release" "m    Build" "$_ETX" "cleaning up" "<now>$_ETX"
assert_eq "nor for the caller's own function" 1 "$(( _TOOK < 0.6 ))"
assert_eq "it exits 130 too" 130 "$_CODE"
_tty 80 "CLEANUP=0.3 BUILD=slow zsh $_COMMAND release" "m    Build" "$_ETX"
assert_contains "left alone, that function finishes" "✗  stopped    Nothing was published." "$_SCREEN"

# At a prompt ctrl-c must stop the function that drew the timeline, not the shell.
_tty 80 "zsh -fi" "% " "PS1=ready:; source $SHUI_DIR/shui.zsh"$'\r' "ready:" \
  "f() { shui timeline start T --steps=A; shui timeline confirm 'Go on?'; print NOT\\REACHED }; f"$'\r' \
  "$_ASK " "$_ETX" "Interrupted." $'print code=$? trap=${+functions[TRAPINT]}\r' "trap=0" $'exit 7\r'
assert_contains "interactive: the rail closes and the code is 130" "code=130 trap=0" "$_SCREEN"
assert_not_contains "interactive: the function stops there" "NOTREACHED" "$_SCREEN"
assert_eq "interactive: the shell lives on" 7 "$_CODE"

# ---------------------------------------------------------------------------
_t_section "the plan, and the tail under the live line"
# ---------------------------------------------------------------------------

for _w in 80 120; do
  _tty $_w "zsh $_COMMAND plan"
  assert_eq "plan changed mid-run at $_w" "$(_fixture plan-changed)" "$_SCREEN"
  assert_eq "plan changed at $_w: exit" 1 "$_CODE"
done
_out=$(zsh $_COMMAND plan </dev/null)
assert_eq "plan changed, piped" "$(_fixture plan-changed)" "$_out"
_tty 80 "BUILD=ok zsh $_COMMAND plan"
assert_not_contains "steps matched by id leave nothing behind" "not run" "$_SCREEN"

_tty 80 "zsh $_COMMAND long" "$_ASK" "<snap>n"
assert_eq "under a question: one gap, then four rows and the rest counted" \
  $'┌  Release 1.4.0\n│\n✓  done       Checked\n│\n◆  your turn  Go on? (y/N)\n│\n○             Build\n○             Sign\n○             Tag\n○             Publish\n○             and 2 more' "$_SNAP"
assert_contains "the answer replaces the tail" \
  $'◇  answered   Go on? no\n│\n-  not run    Build' "$_SCREEN"
assert_not_contains "nothing of the tail is left" "○" "$_SCREEN"

_tty 80 "CHECK_FOR=2 zsh $_COMMAND long" "running" "<snap>" "$_ASK" n
assert_contains "under the spinner too" $'    Checked\n│\n○             Build' "$_SNAP"
_tty 80 "CHECK_FOR=2 SHUI_ICONS=ascii LC_ALL=C zsh $_COMMAND long" "running" "<snap>" "$_ASK" n
assert_contains "without UTF-8 a row is a dot" $'|\n.             Build' "$_SNAP"

_tty 24 "zsh $_COMMAND long" "$_ASK" "<snap>n"
assert_contains "a row is cut to one line" "○             and 2 mo…" "$_SNAP"
_tty 80 "sh -c 'stty rows 11; exec zsh $_COMMAND long'" "$_ASK" "<snap>n"
assert_not_contains "no tail under 12 rows" "○" "$_SNAP"
_tty 80 "sh -c 'stty rows 12; exec zsh $_COMMAND long'" "$_ASK" "<snap>n"
assert_contains "from 12 rows" "○" "$_SNAP"
_out=$(zsh $_COMMAND long </dev/null)
assert_not_contains "none in a pipe" "○" "$_out"

# ---------------------------------------------------------------------------
_t_section "a hidden answer on the rail"
# ---------------------------------------------------------------------------

_tty 80 "zsh $_COMMAND secret" "(hidden)" $'<snap>wrongone\r' "tries left" $'rightone\r'
assert_eq "asked on the rail, the tail under it without its own step" \
  $'┌  Replace GITHUB_TOKEN\n│\n◆  your turn  KeePass password (hidden)\n│\n○             Paste it here\n○             Test it' "$_SNAP"
assert_eq "a wrong answer gives way to a note, the right one to the step" \
  $'┌  Replace GITHUB_TOKEN\n│\n│             That did not open it. 2 tries left.\n│\n✓  done       Opened KeePass\n│\n-  not run    Paste it here\n-  not run    Test it\n│\n✓  done       Unlocked, 8 characters.' "$_SCREEN"
assert_eq "secret: exit" 0 "$_CODE"
assert_not_contains "nothing typed is echoed" "rightone" "$_RAW"
assert_not_contains "not even a wrong one" "wrongone" "$_RAW"

_tty 80 "zsh $_COMMAND secret" "(hidden)" "$_ETX"
assert_contains "ctrl-c is no answer, interrupted" \
  "-  no answer  KeePass password (hidden) interrupted" "${_SCREEN//^C/}"
assert_eq "ctrl-c: exit" 130 "$_CODE"
_tty 80 "sh -c 'stty echo; trap : INT; zsh $_COMMAND secret; stty -a'" "(hidden)" "$_ETX"
assert_contains "and the terminal echoes again" " echo " "${_SCREEN##*Nothing changed.}"
_tty 80 "zsh $_COMMAND secret" "(hidden)" $'\x04'
assert_contains "closed input is no answer too" \
  "-  no answer  KeePass password (hidden) no input" "$_SCREEN"
assert_eq "closed input: exit" 1 "$_CODE"
_out=$(zsh $_COMMAND secret </dev/null); _code=$?
assert_eq "piped: nothing is asked" 2 $_code
assert_not_contains "piped: no question drawn" "your turn" "$_out"
_tty 80 "PATH=$_TMP/nostty:\$PATH zsh $_COMMAND secret"
assert_contains "an error says so" "-  no answer  KeePass password (hidden) could not ask" "$_SCREEN"

# ---------------------------------------------------------------------------
_t_section "a window resized under the live line"
# ---------------------------------------------------------------------------

_label="a label that is far too long to fit on one row of a window of forty columns"
print -r -- "source $SHUI_DIR/shui.zsh; shui timeline start T
shui timeline step '$_label' -- sleep 1; shui timeline end done Ok" >| $_TMP/resize.zsh
_tty 80 "zsh -c '{ sleep 0.4; stty cols 40 </dev/tty } & zsh $_TMP/resize.zsh'"
assert_contains "climbs back over the folded live line" $'\e[1A\r\e[J' "$_RAW"
assert_contains "then cuts it to the new width" "a label that is far too " "$_RAW"
print -r -- "source $SHUI_DIR/shui.zsh; shui timeline start T
shui timeline confirm 'Publish 1.4.0?'; shui timeline end skipped No" >| $_TMP/resize.zsh
_resized="$_SCREEN"
_tty 80 "zsh -c '{ sleep 0.6; stty cols 30 </dev/tty; print -n ready >/dev/tty } & zsh $_TMP/resize.zsh'" ready n
assert_contains "a question folded by the resize is cleared whole" $'\e[1A\r\e[J' "$_RAW"
_SCREEN="$_resized"
assert_contains "the finished line wraps to the new width" "│             long to fit on one row of" "$_SCREEN"

# ---------------------------------------------------------------------------
_t_section "a step that needs the terminal"
# ---------------------------------------------------------------------------

_tty 80 "zsh $_COMMAND signing" "Passphrase:" $'open\r'
assert_eq "it has the screen, then leaves one line" \
  $'┌  Release 1.4.0\n│\nPassphrase:\n│\n✓  done       Sign\n│\n✓  done       Signed.' "$_SCREEN"
assert_not_contains "nothing live is drawn" running "$_RAW"
_tty 80 "zsh $_COMMAND signing" "Passphrase:" $'shut\r'
assert_contains "its failure shows" "✗  stopped    Sign · exit 1" "$_SCREEN"
assert_eq "its exit code is kept" 1 "$_CODE"
_tty 80 "zsh $_COMMAND signing" "Passphrase:" "$_ETX"
assert_contains "ctrl-c there closes the rail, on a line of its own" \
  $'Passphrase:\n│\n✗  stopped    Sign · interrupted\n│\n✗' "$_SCREEN"
assert_eq "and exits 130" 130 "$_CODE"
_tty 80 "sh -c 'stty echo; trap : INT; zsh $_COMMAND signing; stty -a'" "Passphrase:" "$_ETX"
assert_contains "the terminal echoes again" " echo " "${_SCREEN##*Interrupted.}"

# ---------------------------------------------------------------------------
_t_section "step, in this shell"
# ---------------------------------------------------------------------------

source "${SHUI_DIR}/shui.zsh"

shui timeline start T --steps='A|B|A' >/dev/null
for _n in 0 1 2 42 127 255; do
  shui timeline step X -- zsh -c "exit $_n" >/dev/null
  assert_eq "exit $_n comes back" $_n $?
done
shui timeline step X -- zsh -c 'kill -TERM $$' >/dev/null
assert_eq "a signal comes back as 143" 143 $?
( setopt err_exit; shui timeline step X -- true >/dev/null; shui timeline step X -- false >/dev/null; print survived ) >| $_TMP/errexit
assert_eq "under set -e a failed step stops the caller" 1 $?
( setopt no_unset; shui timeline step X --detail -- print hi ) >| $_TMP/nounset 2>&1
assert_eq "works under set -u" $'│\n✓  done       X · hi' "$(<$_TMP/nounset)"

_mine() { print -r -- "one"; print -ru2 -- $'\e[31mtwo\e[0m' }
_out=$(shui timeline step X -- _mine; print -r -- "$SHUI_TIMELINE_OUTPUT")
assert_eq "output is kept untouched for the caller" $'│\n✓  done       X\none\n\e[31mtwo\e[0m' "$_out"
_out=$(shui timeline step X --detail -- printf '10%%\r50%%\r\e[32m100%%\e[0m\n\n')
assert_eq "detail: last line, as a terminal would show it" $'│\n✓  done       X · 100%' "$_out"
_out=$(print -r -- body | { shui timeline step X --detail -- cat })
assert_eq "a piped stdin reaches the command" $'│\n✓  done       X · body' "$_out"
_out=$(print -r -- a | { shui timeline step X --detail -- cat; shui timeline step X --detail -- print b }; print -r -- c | shui timeline step X --detail -- cat)
assert_eq "also at the end of a pipeline, twice" $'│\n✓  done       X · a\n│\n✓  done       X · b\n│\n✓  done       X · c' "$_out"
_out=$(shui timeline step X --detail -- zsh -c 'sleep 5 & print started')
assert_eq "a child left in the background is not waited for" $'│\n✓  done       X · started' "$_out"
_big=$(shui timeline step X -- zsh -c 'for i in {1..3000}; do print line $i; done; exit 3')
assert_eq "a long failure is shown whole" 3002 "${#${(f)_big}}"
assert_contains "to the last line" "line 3000" "$_big"

_out=$(shui timeline note $'\n\n  \n'; shui timeline note $'\n\na\n\nb\n\n'; shui timeline raw $'raw\n\n'; shui timeline raw ""; shui timeline note c)
assert_eq "one empty rail line between entries, never two" \
  $'│\n│             a\n│\n│             b\n│\nraw\n│\n│             c' "$_out"

shui timeline step A -- true >/dev/null
_out=$(shui timeline end done Ok)
assert_eq "announced steps that never ran are listed, once each" \
  $'│\n-  not run    B\n-  not run    A\n│\n✓  done       Ok' "$_out"
shui timeline end done Ok >/dev/null

shui timeline start T --steps='a:Do A|Step 2: do B|b:Do C' >/dev/null
shui timeline step 'Did A' --id=a -- true >/dev/null
assert_eq "a step takes its entry by id" "Step 2: do B|Do C" "${(j:|:)_SHUI_TIMELINE_PENDING}"
assert_eq "a label with a space before its colon is bare" "Step 2: do B|b" "${(j:|:)_SHUI_TIMELINE_PENDING_IDS}"
shui timeline step 'Step 2: do B' -- true >/dev/null
assert_eq "without --id, by label, as before" "Do C" "${(j:|:)_SHUI_TIMELINE_PENDING}"
shui timeline plan 'c:Do D|Do E'
assert_eq "plan replaces what is still to come" "Do D|Do E" "${(j:|:)_SHUI_TIMELINE_PENDING}"
shui timeline step 'Did E' --id='Do E' -- true >/dev/null
_out=$(shui timeline end done Ok)
assert_eq "and end lists the new plan's labels" $'│\n-  not run    Do D\n│\n✓  done       Ok' "$_out"
shui timeline end done Ok >/dev/null
shui timeline start T --steps='a:A' >/dev/null
shui timeline plan ''
assert_eq "an empty plan clears it" 0 ${#_SHUI_TIMELINE_PENDING}
shui timeline end done Ok >/dev/null

# ---------------------------------------------------------------------------
_t_section "state"
# ---------------------------------------------------------------------------

for _sub in step skip plan note raw confirm secret end; do
  _out=$(shui timeline $_sub x -- true 2>&1); _code=$?
  assert_eq "$_sub with no timeline open: exit 1" 1 $_code
  assert_contains "$_sub with no timeline open says so" "no timeline is open" "$_out"
done

# ---------------------------------------------------------------------------
_t_section "mid-run skip"
# ---------------------------------------------------------------------------

_out=$(
  shui timeline start "Sync" --steps="a:Check|b:Upload|c:Verify|d:Cleanup"
  shui timeline step "Checked" --id=a -- true
  shui timeline skip "Upload" --id=b --reason="already up to date"
  shui timeline skip "Verify" --id=c
  shui timeline step "Cleaned up" --id=d -- true
  shui timeline end done "Synced."
)
_expected=$'┌  Sync\n│\n✓  done       Checked\n│\n-  not run    Upload · already up to date\n-  not run    Verify\n│\n✓  done       Cleaned up\n│\n✓  done       Synced.'
assert_eq "mid-run skip packs consecutive entries, consumes pending ids, and continues" "$_expected" "$_out"

_out=$(
  _SHUI_ICONS=ascii
  shui timeline start "Sync"
  shui timeline skip "Upload" --reason="offline"
  shui timeline end done "Done."
)
assert_contains "mid-run skip uses ASCII dash separator in ascii mode" "-  not run    Upload - offline" "$_out"

_out=$(
  shui timeline start "Sync" --steps="a:First|b:Second"
  shui timeline skip "First" --id=a
  shui timeline end stopped "Stopped."
)
_expected=$'┌  Sync\n│\n-  not run    First\n-  not run    Second\n│\n✗  stopped    Stopped.'
assert_eq "mid-run skip packs with trailing pending skipped entries on end" "$_expected" "$_out"

_out=$(shui timeline start T >/dev/null; shui timeline skip 2>&1; print -r -- "rc=$?"; shui timeline end done Ok >/dev/null)
assert_contains "skip with no label returns 1 and prints usage" "Usage: shui timeline skip" "$_out"
assert_contains "skip with no label exits 1" "rc=1" "$_out"

_out=$(shui timeline start T >/dev/null; shui timeline skip --bogus X 2>&1; print -r -- "rc=$?"; shui timeline end done Ok >/dev/null)
assert_contains "skip with unknown option returns 1" "unknown option '--bogus'" "$_out"
assert_contains "skip with unknown option exits 1" "rc=1" "$_out"

trap 'print theirs' INT
shui timeline start T >/dev/null; shui timeline start T2 >/dev/null; shui timeline end done Ok >/dev/null
trap >| $_TMP/trap
assert_contains "end puts the caller's trap back, after two starts" "print theirs" "$(<$_TMP/trap)"
trap - INT
TRAPINT() { print fn }
shui timeline start T >/dev/null; shui timeline end done Ok >/dev/null
assert_contains "or the caller's TRAPINT" "print fn" "${functions[TRAPINT]}"
unfunction TRAPINT

zsh $_COMMAND release </dev/null >| $_TMP/one & _one=$!
BUILD=fail zsh $_COMMAND release </dev/null >| $_TMP/two & _two=$!
wait $_one; wait $_two
assert_eq "two at once: the first is its own" "$(_fixture piped)" "$(<$_TMP/one)"
assert_contains "two at once: so is the second" "exit 1" "$(<$_TMP/two)"
mkdir $_TMP/t
: >| $TREE
zsh -c "TMPDIR=$_TMP/t zsh $_COMMAND release" </dev/null >/dev/null
TMPDIR=$_TMP/t BUILD=slow zsh $_COMMAND release </dev/null >/dev/null & _one=$!
while [[ ! -s $TREE ]]; do zselect -t 2; done
_during=($_TMP/t/*(N))
kill -INT $_one; wait $_one; _code=$?
_left=($_TMP/t/*(N))
assert_eq "INT without a terminal: exit 130" 130 $_code
assert_eq "one capture file during a step" 1 $#_during
assert_eq "none after it, interrupted or not" 0 $#_left

# ---------------------------------------------------------------------------
_t_section "quiet"
# ---------------------------------------------------------------------------

_out=$(SHUI_QUIET=1; shui timeline start T; shui timeline step X -- zsh -c 'print ran >'$_TMP'/ran; exit 5'; print $?; shui timeline skip Y; print $?; shui timeline confirm Q; print $?; shui timeline plan "a:A"; print $?; shui timeline secret S; print $?)
assert_eq "steps run and keep their code; a question is not a yes" $'5\n0\n2\n0\n2' "$_out"
assert_eq "the command really ran" ran "$(<$_TMP/ran)"

# ---------------------------------------------------------------------------
_t_section "wrapping"
# ---------------------------------------------------------------------------

_wrap() { local -a reply; _shui_timeline_wrap "$@"; print -r -- "${(j:|:)reply}" }
assert_eq "greedy on spaces"             "aaa bb|cccc"    "$(_wrap 7 'aaa bb cccc')"
assert_eq "exactly full"                 "aaa bbb|c"      "$(_wrap 7 'aaa bbb c')"
assert_eq "a long word starts a line"    "ab|cdefgh|ij"   "$(_wrap 6 'ab cdefghij')"
assert_eq "wide characters count two"    "日本|語テ|キ a" "$(_wrap 5 '日本語テキ a')"
assert_eq "emoji count two"              "ab|🚀🚀|🚀"     "$(_wrap 5 'ab 🚀🚀🚀')"
assert_eq "no width: one line"           "a b c"          "$(_wrap 0 'a b c')"
assert_eq "colour closes at the break and reopens" \
  $'a \e[31mred\e[0m|\e[31mtext\e[0m b' "$(_wrap 6 $'a \e[31mred text\e[0m b')"
_link=$'\e]8;;https://example.com/a\e\\'
_off=$'\e]8;;\e\\'
assert_eq "a link closes and reopens too" \
  "${_link}acme${_off}|${_link}docs${_off}" "$(_wrap 5 "${_link}acme docs${_off}")"

# ---------------------------------------------------------------------------
_t_section "colour"
# ---------------------------------------------------------------------------

_tty 40 "zsh $_COMMAND release" "$_ASK" y
assert_contains "in a terminal the state is coloured" $'\e[38;5;' "$_RAW"
_tty 40 "NO_COLOR=1 zsh $_COMMAND release" "$_ASK" y
assert_not_contains "NO_COLOR: none" $'\e[38;5;' "$_RAW"
assert_eq "NO_COLOR: the same screen" "$(_fixture normal)" "$_SCREEN"

_tty 80 "BUILD=fail zsh $_COMMAND release"
assert_contains "stopped is bold and red" "$SHUI_BOLD${SHUI_COLOR_ERROR}✗  stopped    " "$_RAW"
assert_contains "a step that never ran is dimmed, label included" "${SHUI_COLOR_MUTED}Publish$SHUI_RESET" "$_RAW"
assert_contains "the ending is in bold" $'\e[1mNothing was published.\e[0m' "$_RAW"
print -r -- "source $SHUI_DIR/shui.zsh; shui timeline start T
shui timeline end skipped 'Nothing was published, and nothing changed.'" >| $_TMP/ending.zsh
_tty 40 "zsh $_TMP/ending.zsh"
assert_contains "a long ending has no rail under it" \
  $'-  not run    Nothing was published, and\n              nothing changed.' "$_SCREEN"
assert_contains "and stays bold on its second line" $'\e[1mnothing changed.\e[0m' "$_RAW"

# ---------------------------------------------------------------------------
_t_section "safety"
# ---------------------------------------------------------------------------

assert_eq "no test opened anything or called GitHub" "" "$(cat $_TMP/calls 2>/dev/null)"
rm -rf "$_TMP"

_t_results
