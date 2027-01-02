#!/usr/bin/env zsh
#
# shui quote — the gutter in front of another program's words.
#
#   - the static block matches the spec's cases byte for byte
#   - `quote end` states, streams and exit suffix
#   - without a terminal, `quote run` leaves the output and the exit code alone
#   - the filter keeps the gutter through colours, redraws and long lines
#   - in a real pseudo-terminal (zsh/zpty): typed answers, --plain, --pipe, and
#     on macOS the inner terminal, Ctrl-C and the tty coming back
#
# Run: zsh tests/test-quote.zsh
#

SHUI_DIR="${0:A:h}/.."
source "${0:A:h}/_harness.zsh"

unset ITERM_SESSION_ID NO_COLOR
export SHUI_ICONS=unicode

_t_title "test-quote"

# A clean shell without colour and without a terminal on any stream it writes.
_plain_run() {
  env -u FORCE_COLOR NO_COLOR=1 zsh -f -c 'source "$1"/shui.zsh; eval "$2"' _ "$SHUI_DIR" "$1" </dev/null
}

# ---------------------------------------------------------------------------
_t_section "static block (spec cases)"

assert_eq "labelled" $'  ┆ from codex · 14:02\n  ┆ first line\n  ┆ second line' \
  "$(_plain_run 'shui quote --label="from codex · 14:02" "first line" "second line"')"
assert_eq "plain" $'  ┆ first line\n  ┆ second line' \
  "$(_plain_run 'shui quote "first line" "second line"')"
assert_eq "ascii" $'  : from codex - 14:02\n  : first line\n  : second line' \
  "$(SHUI_ICONS=ascii _plain_run 'shui quote --label="from codex - 14:02" "first line" "second line"')"
assert_eq "empty row keeps the gutter, with no trailing space" $'  ┆ a\n  ┆\n  ┆ b' \
  "$(_plain_run 'shui quote $'"'"'a\n\nb'"'"'')"
assert_eq "stdin, asked for with -, last line unterminated" $'  ┆ x\n  ┆ y' \
  "$(_plain_run 'printf "x\ny" | shui quote -')"
assert_eq "stdin is left alone unless asked for" $'  ┆ cmd\nkept' \
  "$(_plain_run 'print kept | { shui quote --label=cmd; cat }')"

# ---------------------------------------------------------------------------
_t_section "quote end"

assert_eq "ok"           "✓ Done"                    "$(_plain_run 'shui quote end ok Done')"
assert_eq "warn, stderr" "⚠ Partly · exit 2"         "$(_plain_run 'shui quote end warn Partly --code=2 2>&1 >/dev/null')"
assert_eq "fail, stderr" "✗ gem update failed · exit 1" \
  "$(_plain_run 'shui quote end fail "gem update failed" --code=1 2>&1 >/dev/null')"
assert_eq "fail says nothing on stdout" "" "$(_plain_run 'shui quote end fail no 2>/dev/null')"
assert_eq "no gutter on an ending" "✓ Done" "$(_plain_run 'shui quote end ok Done')"
assert_eq "unknown state" 2 "$(_plain_run 'shui quote end nope x 2>/dev/null; print $?')"

# ---------------------------------------------------------------------------
_t_section "a command and its ending (spec cases)"

assert_eq "command" $'  ┆ gem update\n  ┆ Updating installed gems\n  ┆ Updating rbs\n✓ Installed gems updated' \
  "$(_plain_run 'shui quote --label="gem update" "Updating installed gems" "Updating rbs"; shui quote end ok "Installed gems updated"')"
assert_eq "command-failed" $'  ┆ gem update\n  ┆ ERROR:  Error installing rbs\n✗ gem update failed · exit 1' \
  "$(_plain_run 'shui quote --label="gem update" "ERROR:  Error installing rbs"; shui quote end fail "gem update failed" --code=1 2>&1')"
assert_eq "command-ascii" $'  : gem update\n  : ERROR:  Error installing rbs\nx gem update failed - exit 1' \
  "$(SHUI_ICONS=ascii _plain_run 'shui quote --label="gem update" "ERROR:  Error installing rbs"; shui quote end fail "gem update failed" --code=1 2>&1')"

# ---------------------------------------------------------------------------
_t_section "run without a terminal"

assert_eq "command line quoted, output untouched" $'  ┆ printf a\\nb\na\nb' \
  "$(_plain_run 'shui quote run -- printf "a\nb"')"
assert_eq "exit code" 3 "$(_plain_run 'shui quote run --label= -- sh -c "exit 3"; print $?')"
assert_eq "--pipe without a terminal is plain" $'out\nrc=4' \
  "$(_plain_run 'f() { print out; return 4 }; shui quote run --label= --pipe -- f; print rc=$?')"
assert_eq "a function keeps its state" "kept" \
  "$(_plain_run 'f() { typeset -g S=kept }; shui quote run --label= -- f; print $S')"
assert_eq "env prefix reaches the command" "bar" \
  "$(_plain_run 'FOO=bar shui quote run --label= -- sh -c "echo \$FOO"')"
assert_eq "set -euo pipefail: success goes on" "after" \
  "$(_plain_run 'set -euo pipefail; shui quote run --label= -- true; shui quote --label=; print after')"
assert_eq "set -e: a failure stops the script, as the bare command would" "" \
  "$(_plain_run 'set -e; shui quote run --label= -- false; print after')"
assert_eq "label replaces the command line" "  ┆ curl x | sh" \
  "$(_plain_run 'shui quote run --label="curl x | sh" -- true')"
assert_eq "no command is a usage error" 2 "$(_plain_run 'shui quote run 2>/dev/null; print $?')"

# ---------------------------------------------------------------------------
_t_section "filter"

_HELPER="$SHUI_DIR/src/components/quote.pl"
_filter() { printf "$1" | perl "$_HELPER" filter ${2:-20} '| ' '|' $'\n'; }

if (( $+commands[perl] )); then
  E=$'\e' R=$'\r'
  assert_eq "every row" $'| a\n| b' "$(_filter 'a\r\nb\r\n')"
  assert_eq "no final newline" $'| a\nx' "$(_filter 'a'; print x)"
  assert_eq "blank row, no trailing space" $'| a\n|\n| b' "$(_filter 'a\n\nb\n')"
  assert_eq "long line wraps inside the gutter" $'| abcde\n| fghij\n| k' "$(_filter 'abcdefghijk\n' 5)"
  assert_eq "exactly the width adds no row" $'| abcde\n| f' "$(_filter 'abcde\r\nf\r\n' 5)"
  assert_eq "wide characters count two" $'| 日本\n| 語' "$(_filter '日本語\n' 5)"
  assert_eq "colour carries over a row" "${E}[0m| ${E}[32ma"$'\n'"${E}[0m| ${E}[32mb${E}[0m" \
    "$(_filter '\033[32ma\nb\033[0m\n')"
  assert_eq "carriage return redraws the gutter" "| 10%${R}| 99%" "$(_filter '10%%\r99%%')"
  assert_eq "erased line gets its gutter back" "| a${E}[2K${R}| ${E}[6Gb" "$(_filter 'a\033[2Kb')"
  assert_eq "column moves shift past the gutter" "| a${E}[9Gb" "$(_filter 'a\033[5Gb')"
  assert_eq "moving left never enters the gutter" "| ab${R}| c" "$(_filter 'ab\033[9Dc')"
  assert_eq "tabs stop as the command saw them" "| a       b" "$(_filter 'a\tb')"
  assert_eq "a hidden cursor is shown again" "| a"$'\n'"${E}[?25h" "$(_filter '\033[?25la' | sed "s/^.\[?25l//")"
  assert_eq "a link is not counted as text" "| ${E}]8;;u${E}\\abcde${E}]8;;${E}\\" \
    "$(_filter '\033]8;;u\033\\abcde\033]8;;\033\\' 5)"
  assert_eq "a sequence cut between two reads" "${E}[0m| ${E}[31mx${E}[0m" \
    "$({ printf '\033[3'; sleep 0.2; printf '1mx\033[0m' } | perl "$_HELPER" filter 20 '| ' '|' $'\n')"
  _filter '\033]777;shui-quote;interrupt\a' >/dev/null
  assert_eq "a reported Ctrl-C exits 3" 3 "$?"
else
  print -r -- "    (perl not found: filter skipped)"
fi

# ---------------------------------------------------------------------------
_t_section "in a pseudo-terminal"

zmodload zsh/zpty 2>/dev/null

# _pty <script> [<wait-for> <keys>]: runs it in a terminal of its own and leaves
# everything it wrote, escapes stripped, in REPLY.
_pty() {
  setopt localoptions extendedglob
  local script=$1 marker=${2:-} keys=${3:-} out="" chunk
  local -i sent=0 i
  zpty -b q "env -u FORCE_COLOR NO_COLOR=1 TERM=xterm SHUI_ICONS=unicode zsh -f -c ${(q)script} _ ${(q)SHUI_DIR}"
  for (( i = 0; i < 400; i++ )); do
    while zpty -r -t q chunk; do out+=$chunk; done
    if (( ! sent )) && [[ -n $marker && $out == *${marker}* ]]; then
      zpty -w -n q "$keys"
      sent=1
    fi
    [[ $out == *__END__* ]] && break
    sleep 0.05
  done
  zpty -d q
  REPLY=${out//$'\r'/}
}

if (( $+modules[zsh/zpty] && $+commands[perl] )); then
  _prelude='source "$1"/shui.zsh; '

  _pty "${_prelude}"'ask() { local a; read "a?Plain? "; print "said $a"; typeset -g S=kept }; shui quote run --plain -- ask; print "state=$S"; print __END__' 'Plain? ' $'yes\r'
  assert_contains "--plain: the question is asked, with no gutter" $'\nPlain? ' "$REPLY"
  assert_contains "--plain: and answered in this shell" $'said yes\nstate=kept' "$REPLY"
  assert_not_contains "--plain: output has no gutter" "┆ said" "$REPLY"

  _pty "${_prelude}"'f() { print from-f; return 4 }; shui quote run --label=f --pipe -- f; print "rc=$?"; print __END__'
  assert_contains "--pipe: a function behind the gutter" "  ┆ from-f" "$REPLY"
  assert_contains "--pipe: its exit code" "rc=4" "$REPLY"

  _pty "set -euo pipefail; ${_prelude}"'f() { print out; return 3 }; shui quote run --pipe -- f || print "rc=$?"; shui quote run --label= -- sh -c "exit 4" || print "rc=$?"; shui quote run --label=g -- f || print "rc=$?"; shui quote end ok Done; print after; print __END__'
  assert_contains "set -euo pipefail: every mode returns and the script goes on" $'rc=3\n' "$REPLY"
  assert_contains "set -euo pipefail: the ending and what follows" $'Done\nafter' "$REPLY"
  assert_not_contains "set -euo pipefail: no unset parameter" "parameter not set" "$REPLY"

  _pty 'stty rows 24 cols 30; '"${_prelude}"'shui quote "$(printf "%060d" 7)" $'"'"'\e[32m'"'"'"$(printf "%040d" 8)"; print __END__'
  assert_contains "static: a long word wraps inside the gutter" $'\n  ┆ 00000007\n' "$REPLY"
  assert_contains "static: so does a coloured line" $'00000000000008' "$REPLY"
  _rows=(${(M)${(f)REPLY}:#*┆ *})
  assert_eq "static: every row of both has its gutter" 5 "${#_rows}"

  _pty 'stty rows 24 cols 20; '"${_prelude}"'shui quote run --label= -- sh -c "echo narrow"; print __END__'
  assert_not_contains "too narrow: no gutter on the output" "┆ narrow" "$REPLY"

  if [[ $OSTYPE == darwin* && -x /usr/bin/script ]]; then
    _pty "${_prelude}"'shui quote run --label= -- sh -c "[ -t 1 ] && echo tty; tput cols; exit 5"; print "rc=$?"; print __END__'
    assert_contains "the command sees a terminal" "  ┆ tty" "$REPLY"
    assert_contains "four columns narrower" "  ┆ 76" "$REPLY"
    assert_contains "its exit code" "rc=5" "$REPLY"

    _pty "${_prelude}"'shui quote run --label= -- sh -c "printf \"Name? \"; read n; echo hello \$n"; print __END__' 'Name? ' $'Ada\r'
    assert_contains "an unexpected question is visible and answerable" "  ┆ Name? hello Ada" "$REPLY"

    _pty "${_prelude}"'shui quote run --label= -- sh -c "[ -t 0 ] || echo notty" </dev/null; print __END__'
    assert_contains "a redirected stdin stays redirected" "  ┆ notty" "$REPLY"

    _pty "${_prelude}"'before=$(stty -g); trap "print trapped" INT; shui quote run --label= -- sh -c "echo waiting; sleep 30; echo slept"; print "rc=$?"; [[ $before == $(stty -g) ]] && print stty-same; print __END__' 'waiting' $'\C-c'
    assert_contains "Ctrl-C reaches the caller's shell" "trapped" "$REPLY"
    assert_contains "and stops the command" "rc=130" "$REPLY"
    assert_not_contains "which did not carry on" $'┆ slept' "$REPLY"
    assert_contains "the terminal comes back as it was" "stty-same" "$REPLY"
  else
    print -r -- "    (not macOS: the inner terminal is not used here)"
    _pty "${_prelude}"'shui quote run --label= -- sh -c "echo as-is"; print __END__'
    assert_not_contains "elsewhere the output is left as it is" "┆ as-is" "$REPLY"
  fi
else
  print -r -- "    (zsh/zpty or perl not found: terminal cases skipped)"
fi

_t_results
