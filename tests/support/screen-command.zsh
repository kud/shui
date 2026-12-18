#!/usr/bin/env zsh
#
# The scripts behind tests/test-screen-full.zsh, run as real processes on a
# pseudo-terminal. Not a suite: `mise test` globs tests/*.zsh only.
#
#   screen-command.zsh exit|read|resize|timeline|term|radio|inline|nested|current
#
# Each one enters the full screen, queues the receipt line "receipt: kept" and
# prints <<ready>> once it is waiting for the test.

source "${0:A:h}/../../shui.zsh"

# For the test to send TERM to; on a terminal only, so a pipe reads clean.
[[ -t 1 ]] && print -r -- "<<pid $$>>"

_enter() {
  shui screen enter --title="Rotate secrets" --right="1 pick · 2 rotate" --footer="esc quit"
  print -r -- "in the body"
  shui screen receipt "receipt: kept"
}

case "$1" in
  # `exit 1` from inside a function, the screen never left by hand.
  exit)
    _enter
    _fail() { exit 1 }
    _fail ;;

  # Waiting on a key through shui's own reader: ctrl-c, or a key.
  read)
    _enter
    print -r -- "<<ready>>"
    _shui_read_key || exit 2
    print -r -- "key: $REPLY"
    shui screen leave
    print -r -- "after leave" ;;

  # The window changes size while the script waits on a key.
  resize)
    _enter
    { sleep 0.4; stty rows 20 cols 50 </dev/tty } &!
    print -r -- "<<ready>>"
    _shui_read_key || exit 2
    exit 0 ;;

  # A timeline step running inside the screen: its trap and the screen's chain.
  timeline)
    _enter
    shui timeline start "Release" --steps="build:Build"
    print -r -- "<<ready>>"
    shui timeline step --id=build "Build" -- sleep 5
    shui timeline end done "Built." ;;

  # TERM from outside, while waiting.
  term)
    _enter
    print -r -- "<<ready>>"
    sleep 5 &
    wait ;;

  # A list in a subshell, $(shui radio …), sizes itself to the body.
  radio)
    _enter
    print -r -- "<<ready>>"
    picked=$(shui radio Pick a b c d e f g h i j k l m n o p)
    shui screen receipt "picked $picked" ;;

  # SHUI_NO_SCREEN=1 or no terminal: everything inline.
  inline)
    _enter
    shui screen frame --footer="ignored"
    shui screen clear
    shui screen tick
    shui screen active && print -r -- "active"
    shui screen leave
    print -r -- "after leave" ;;

  # The receipt kept current with --clear: a Ctrl-C leaves the latest one only.
  current)
    _enter
    shui screen receipt --clear -- "receipt: 1 of 3"
    shui screen receipt --clear -- "receipt: 2 of 3" "receipt: next line"
    print -r -- "<<ready>>"
    _shui_read_key || exit 2
    exit 0 ;;

  # An INT trap the caller set before entering survives, and still runs.
  nested)
    trap 'print -r -- "caller trap ran"' INT
    _enter
    print -r -- "<<ready>>"
    sleep 5 &
    wait ;;
esac
