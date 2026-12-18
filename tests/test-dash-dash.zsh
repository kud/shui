#!/usr/bin/env zsh
#
# `--` ends a component's options. Everything after it is literal text, so a
# caller can print a message that starts with a dash ("--force", "-h", "-n")
# without it being read as a flag, and without `echo` eating it. Without `--`
# nothing changes.
#
# Run: zsh tests/test-dash-dash.zsh
#

SHUI_DIR="${0:A:h}/.."
source "${0:A:h}/_harness.zsh"

unset ITERM_SESSION_ID
export SHUI_ICONS=none
export SHUI_THEME=plain
source "${SHUI_DIR}/shui.zsh"

_t_title "test-dash-dash"

_plain_out() { strip_ansi "$("$@" 2>&1)"; }

# ---------------------------------------------------------------------------
# 1. The helper
# ---------------------------------------------------------------------------
_t_section "_shui_positional"

_pos() { local -a reply; _shui_positional "$@"; print -r -- "${#reply}:${(j:|:)reply}"; }
assert_eq "no -- leaves the arguments alone"     "2:a|-b"     "$(_pos a -b)"
assert_eq "leading -- is dropped"                "2:-h|x"     "$(_pos -- -h x)"
assert_eq "only the first -- is dropped"         "2:a|--"     "$(_pos a -- --)"
assert_eq "-- between arguments"                 "2:warning|-n" "$(_pos warning -- -n)"
assert_eq "nothing at all"                       "0:"         "$(_pos)"

# ---------------------------------------------------------------------------
# 2. Text and messages
# ---------------------------------------------------------------------------
_t_section "text and messages"

assert_eq "text: a flag-shaped sentence"   "--force is dangerous" "$(_plain_out shui text -- "--force is dangerous")"
assert_eq "text: a type word stays a word" "success"              "$(_plain_out shui text -- success)"
assert_eq "text: --color= after -- is text" "--color=error"       "$(_plain_out shui text -- --color=error)"
assert_eq "text: type before --, -n after" "-n"                   "$(_plain_out shui text success -- -n)"
assert_eq "text: literal --"               "--"                   "$(_plain_out shui text -- --)"
assert_eq "text: literal -h, not help"     "-h"                   "$(_plain_out shui text -- -h)"
for _style in bold dim italic underline; do
  assert_eq "${_style}: literal -n is printed" "-n" "$(_plain_out shui "$_style" -- -n)"
done

assert_eq "info: literal -h"               "i -h"  "$(_plain_out shui info -- -h)"
assert_contains "success: literal -- shows" "--"   "$(_plain_out shui success -- --)"
assert_contains "warning: literal -n"      "-n"    "$(_plain_out shui warning -- -n)"
assert_contains "error: flag-shaped text"  "--force is dangerous" "$(_plain_out shui error -- "--force is dangerous")"
assert_contains "message info: literal -h" "-h"    "$(_plain_out shui message info -- -h)"
assert_eq "muted: literal -n"              "-n"    "$(_plain_out shui muted -- -n)"
assert_contains "task-start: literal -n"   "-n"    "$(_plain_out shui task-start -- -n)"
assert_contains "title: literal --x"       "--x"   "$(_plain_out shui title -- --x)"
assert_contains "section: literal -h"      "-h"    "$(_plain_out shui section -- -h)"
assert_contains "badge: type then literal text" " -x " "$(_plain_out shui badge warning -- -x)"
assert_contains "hyperlink: literal -- is the text" $'\e\\--\e' "$(shui hyperlink -- -- u)"

# ---------------------------------------------------------------------------
# 3. Components with options
# ---------------------------------------------------------------------------
_t_section "components with options"

assert_contains "fence: --char= after -- is the label" "── --char=x ──" "$(_plain_out shui fence -- --char=x)"
assert_contains "box: --title= after -- is content" "│  --title=x" "$(_plain_out shui box -- --title=x)"
assert_not_contains "box: no title drawn from it"   "┌──── --title" "$(_plain_out shui box -- --title=x)"
assert_contains "table: --sep= after -- is a cell" "--sep=x" "$(_plain_out shui table -- "--sep=x|b" "c|d")"
assert_contains "row: -- before the variant"     "--tag" "$(_plain_out shui row -- success --tag x)"
assert_eq "typewriter: literal -n"               "-n"    "$(_plain_out shui typewriter --delay=0 -- -n)"
_out=$(_plain_out shui fade-in --steps=0 -- --steps=3)
assert_eq "fade-in: literal --steps=3"           "--steps=3" "${_out//$'\r'/}"

# ---------------------------------------------------------------------------
# 4. usage
# ---------------------------------------------------------------------------
_t_section "usage"

shui usage --name=x -- >/dev/null 2>&1
assert_exit_ok "usage: a trailing -- is accepted" $?
_out=$(shui usage --name=x -- --summary=y 2>&1); _rc=$?
assert_eq "usage: a flag after -- is not read as one (exit 1)" "1" "$_rc"
assert_contains "usage: says why" "after --" "$_out"
assert_eq "usage: output without -- is unchanged" \
  "$(shui usage --name=x --summary=y --width=60)" \
  "$(shui usage --name=x --summary=y --width=60 --)"

# ---------------------------------------------------------------------------
# 5. Without -- nothing changes
# ---------------------------------------------------------------------------
_t_section "without --"

assert_eq "text: type word still sets the colour" "hi" "$(_plain_out shui text success hi)"
assert_eq "text: --color= still parsed"           "hi" "$(_plain_out shui text --color=error hi)"
assert_contains "help still answers -h"            "Usage: shui info" "$(_plain_out shui info -h)"
assert_contains "fence: --char= still parsed"     "xx label xx" "$(_plain_out shui fence label --char=x)"
assert_contains "box: --title= still parsed"      " T " "$(_plain_out shui box --title=T body)"
_out=$(shui usage --name=x --bogus 2>&1); _rc=$?
assert_eq "usage: an unknown flag still exits 1"  "1" "$_rc"

# ---------------------------------------------------------------------------
# 6. Pickers, through a pseudo-terminal
# ---------------------------------------------------------------------------
_t_section "pickers"

zmodload zsh/zpty zsh/zselect

_pty() {
  local code=$1 ready=$2 key fd
  shift 2
  _PTY=""
  zpty -b _t_pty "stty rows 12 cols 60; $code; print -r -- \"<<end \$?>>\""
  fd=$REPLY
  _pty_wait "$ready" || _PTY+="<<timeout before the prompt>>"
  for key in "$@"; do
    zpty -w -n _t_pty "$key"
    _pty_wait "" 0.05
  done
  _pty_wait "<<end" || _PTY+="<<timeout>>"
  zpty -d _t_pty
  _PTY="${_PTY//$'\r'/}"
}

_pty_wait() {
  local want="$1" chunk
  local -F end=$(( EPOCHREALTIME + ${2:-10} ))
  while (( EPOCHREALTIME < end )); do
    zselect -t 5 -r $fd 2>/dev/null
    while zpty -r -t _t_pty chunk 2>/dev/null; do _PTY+=$chunk; done
    [[ -n "$want" && "$_PTY" == *"$want"* ]] && return 0
  done
  [[ -z "$want" ]]
}

_pty 'out=$(shui radio -- -h a -- -n); print -r -- "<<rc=$?>><<out=$out>>"' "-n" j $'\n'
assert_contains "radio: -h is the prompt, -- an option" "<<rc=0>><<out=-->>" "$_PTY"
assert_contains "radio: the prompt is drawn"            "-h" "$_PTY"

_pty 'out=$(shui multiselect -- -n a); print -r -- "<<rc=$?>><<out=$out>>"' "space" ' ' $'\n'
assert_contains "multiselect: -n is the prompt" "<<rc=0>><<out=a>>" "$_PTY"

_pty 'shui confirm -- -n; print -r -- "<<rc=$?>>"' "[" y $'\n'
assert_contains "confirm: -n is the question" "-n [" "$_PTY"
assert_contains "confirm: still answers"      "<<rc=0>>" "$_PTY"

_pty 'shui confirm --default=y -- --default=n; print -r -- "<<rc=$?>>"' "[" $'\n'
assert_contains "confirm: --default= after -- is the question" "--default=n [" "$_PTY"
assert_contains "confirm: the real default stands"             "<<rc=0>>" "$_PTY"

_pty 'out=$(shui input -- -h); print -r -- "<<out=$out>>"' "-h" v $'\n'
assert_contains "input: -h is the prompt" "<<out=v>>" "$_PTY"

# ---------------------------------------------------------------------------
# Results
# ---------------------------------------------------------------------------
_t_results || exit 1
