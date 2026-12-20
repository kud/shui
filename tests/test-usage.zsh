#!/usr/bin/env zsh
#
# Tests for `shui usage` — command help in one shape.
# The plain rendering is the design, so it is compared byte for byte against
# tests/fixtures/usage; colour is asserted separately, one style at a time.
# Run: zsh tests/test-usage.zsh
#

SHUI_DIR="${0:A:h}/.."
source "${0:A:h}/_harness.zsh"

_FIX="${SHUI_DIR}/tests/fixtures/usage"
_TMP=$(mktemp -d)
trap 'command rm -rf -- "$_TMP"' EXIT

_t_title "test-usage"

# Render in a fresh shell so each case picks its own environment. Colour is off
# unless the case asks for it; stdin carries the arguments, one per line.
_render() {  # _render <env assignments…> -- <shui usage arguments…>
  local -a envs=()
  while [[ $1 != -- ]]; do envs+=("$1"); shift; done; shift
  print -rl -- "$@" > "$_TMP/args"
  env -u FORCE_COLOR "${envs[@]}" zsh -fc "
    source '${SHUI_DIR}/shui.zsh'
    args=(\"\${(@f)\$(<'$_TMP/args')}\")
    shui usage \"\${(@)args}\"
  "
}

# Byte-exact: `cmp`, not a string compare, so a missing or an extra newline at
# the end is a failure too.
assert_fixture() {  # assert_fixture <desc> <fixture> <env…> -- <args…>
  local desc="$1" fixture="$2"; shift 2
  _render "$@" > "$_TMP/out" 2> "$_TMP/err"
  if cmp -s "$_TMP/out" "$_FIX/$fixture" && [[ ! -s "$_TMP/err" ]]; then
    _t_pass "$desc"
  else
    _t_fail "$desc"
    diff "$_FIX/$fixture" "$_TMP/out" | sed 's/^/      /'
    [[ -s "$_TMP/err" ]] && sed 's/^/      stderr: /' "$_TMP/err"
    _FAILURES+=("✗ ${desc}")
  fi
}

_FULL=(
  --name=tmp --summary="temporary file manager"
  --direct="tmp <command> [options]"
  --interactive="tmp|opens a picker"
  --command="open|open tmp folder in Finder"
  --command="clean|move all contents to trash"
  --option="-y, --yes|do not ask"
  --option="--dry-run|list what would be trashed, touch nothing"
  --example="tmp clean --dry-run|list what would be trashed"
  --example="tmp prune --older 14"
  --see="ambre tools --help"
)

# ---------------------------------------------------------------------------
_t_section "syntax"
# ---------------------------------------------------------------------------

zsh -n "${SHUI_DIR}/src/components/usage.zsh" 2>/dev/null
assert_exit_ok "zsh -n usage.zsh" $?

# ---------------------------------------------------------------------------
_t_section "the reference shape, wherever colour is off"
# ---------------------------------------------------------------------------

assert_fixture "piped"                    full.txt -- $_FULL
assert_fixture "NO_COLOR"                 full.txt NO_COLOR=1 -- $_FULL
assert_fixture "TERM=dumb"                full.txt TERM=dumb -- $_FULL
assert_fixture "SHUI_ICONS=none"          full.txt SHUI_ICONS=none -- $_FULL
assert_fixture "SHUI_ICONS=ascii"         full.txt SHUI_ICONS=ascii -- $_FULL
assert_fixture "SHUI_ICONS=emoji"         full.txt SHUI_ICONS=emoji -- $_FULL
assert_fixture "SHUI_THEME=plain"         full.txt SHUI_THEME=plain -- $_FULL
assert_fixture "SHUI_THEME=minimal"       full.txt SHUI_THEME=minimal NO_COLOR=1 -- $_FULL

_render -- $_FULL > "$_TMP/out"
[[ "$(head -c 1 "$_TMP/out")" != $'\n' && -n "$(head -n 1 "$_TMP/out")" ]] \
  && _t_pass "no leading blank line" || _t_fail "no leading blank line"
[[ -n "$(tail -n 1 "$_TMP/out")" ]] \
  && _t_pass "no trailing blank line" || _t_fail "no trailing blank line"
assert_eq "never two blank lines in a row" "0" \
  "$(awk 'NR > 1 && prev == "" && $0 == "" { n++ } { prev = $0 } END { print n + 0 }' "$_TMP/out")"
assert_eq "a blank line before each heading, none after" \
  "Usage Commands Options Examples See ambre tools --help" \
  "$(awk 'prev == "" && NR > 1 { printf "%s%s", sep, $0; sep = " " } { prev = $0 }' "$_TMP/out")"

# ---------------------------------------------------------------------------
_t_section "shapes"
# ---------------------------------------------------------------------------

assert_fixture "direct forms only: no interactive row" direct-only.txt -- \
  --name=brew-sync --summary="install what the Brewfile lists" \
  --direct="brew-sync [options]" --direct="brew-sync --check" \
  --option="--check|report drift, change nothing"

assert_fixture "--name alone: its own name as the direct form" bare.txt -- --name=now
assert_fixture "--name alone, --no-help-row: Usage only" bare-no-help-row.txt -- \
  --name=now --no-help-row

assert_fixture "groups sit between Options and Examples, in the order given" groups.txt -- \
  --name=vault --summary="secrets in the keychain" \
  --see="vault(1)" \
  --example="vault get GITHUB_TOKEN" \
  --group=Environment \
  --row="VAULT_KEYCHAIN_NAME|keychain to read, default login" \
  --row="VAULT_TTL|seconds a value stays cached" \
  --interactive="vault|opens a picker" \
  --direct="vault get <key>" \
  --group="Exit codes" --row="0|found" --row="1|not found" --row="2|keychain locked" \
  --group=Empty \
  --command="get|print one secret" --command="set|store one secret" \
  --direct="vault set <key> <value>" \
  --interactive="vault get|picks the key"

assert_fixture "the first pipe splits, \\| is a pipe in the term, a direct form is literal" pipes.txt -- \
  --name=fmt --direct="fmt [--mode=a|b] <file>" \
  --option='--mode=a\|b|a keeps tabs | b turns them into spaces' \
  --option="--sep=<char>|column separator, default |" \
  --example='fmt notes.md \| pbcopy|pipes stay literal | here too'

_out=$(_render -- --name=x --example="cat notes.md | pbcopy" --no-help-row)
assert_eq "an unescaped pipe in an example starts the note" \
  "  cat notes.md · pbcopy" "${${(f)_out}[-1]}"

# ---------------------------------------------------------------------------
_t_section "the help row"
# ---------------------------------------------------------------------------

assert_fixture "an --option naming --help replaces the automatic row" own-help.txt -- \
  --name=tmp --option="-y, --yes|do not ask" \
  --option="--help, --aide|show this help, in French too"
assert_fixture "--no-help-row leaves it out" no-help-row.txt -- \
  --name=tmp --option="-y, --yes|do not ask" --no-help-row

_out=$(_render -- --name=tmp --option="-y|yes" --option="-v|verbose")
assert_eq "appended last" "  -h, --help  show this help" "${${(f)_out}[-1]}"

# ---------------------------------------------------------------------------
_t_section "wrapping"
# ---------------------------------------------------------------------------

_WRAP=(
  --name=tmp --summary="temporary file manager"
  --direct="tmp <command> [options]"
  --command="clean|move all contents to trash, after listing them and asking once"
  --option="--older <days>|only what has not been touched for that many days"
  --example="tmp clean --dry-run|list what would be trashed, touch nothing"
)
assert_fixture "44 columns: descriptions wrap under their own column" wrap-44.txt -- \
  $_WRAP --width=44

_wide=$(_render -- $_WRAP --width=200)
assert_eq "nothing wraps when there is room" "10" "${#${(f)_wide}}"

_out=$(_render -- $_WRAP --width=44)
_over=0
for _line in "${(@f)_out}"; do
  [[ "$_line" == "  tmp clean --dry-run"* ]] && continue   # examples are never cut
  (( ${#_line} > 44 )) && (( _over++ ))
done
assert_eq "no wrapped row is wider than the width" "0" "$_over"

_out=$(_render -- --name=x --option="--a-very-long-option-name=<value>|one two three four five six" --width=40)
assert_contains "a column too narrow to wrap is left to the terminal" \
  "  --a-very-long-option-name=<value>  one two three four five six" "$_out"

# No terminal to ask (the suite runs piped, and CI has no tty at all) means 80.
_long="a description that is long enough to need a second line once the row reaches eighty columns"
_out=$(_render -- --name=x --option="--flag|$_long" </dev/null)
assert_contains "80 columns when the width is unknown" \
  $'  --flag      a description that is long enough to need a second line once the\n              row reaches eighty columns' "$_out"

# ---------------------------------------------------------------------------
_t_section "locale"
# ---------------------------------------------------------------------------

_c_locale() {
  print -rl -- "$@" > "$_TMP/args"
  env -i HOME="$HOME" PATH="$PATH" TERM=dumb LC_ALL=C zsh -fc "
    source '${SHUI_DIR}/shui.zsh'
    args=(\"\${(@f)\$(<'$_TMP/args')}\")
    shui usage \"\${(@)args}\"
  "
}
_c_locale $_FULL > "$_TMP/out" 2> "$_TMP/err"
cmp -s "$_TMP/out" "$_FIX/full-ascii.txt" \
  && _t_pass "non-UTF-8 locale: the middle dot becomes a hyphen" \
  || { _t_fail "non-UTF-8 locale: the middle dot becomes a hyphen"; diff "$_FIX/full-ascii.txt" "$_TMP/out" | sed 's/^/      /'; _FAILURES+=("✗ non-UTF-8 locale"); }
assert_eq "and nothing is said on stderr" "" "$(<"$_TMP/err")"
_nonascii=$(LC_ALL=C grep -c '[^ -~]' "$_TMP/out" || true)
assert_eq "no byte above 0x7F is written" "0" "${_nonascii:-0}"

# Terms with different numbers of hyphens: the measurement used to count each
# hyphen twice outside UTF-8, so the column only held when they happened to match.
_out=$(_c_locale --name=x --option="-a|one" --option="--a-b-c-d-e-f|two" --no-help-row)
assert_contains "non-UTF-8 locale: the column still aligns (short term)" "  -a             one" "$_out"
assert_contains "non-UTF-8 locale: the column still aligns (long term)"  "  --a-b-c-d-e-f  two" "$_out"

_dot=$(_render LC_ALL=C.UTF-8 -- --name=a --summary=b | head -n 1 | od -An -tx1 | tr -d ' \n')
assert_eq "UTF-8: the separator is U+00B7" "6120c2b720620a" "$_dot"

# ---------------------------------------------------------------------------
_t_section "style reinforces, never carries"
# ---------------------------------------------------------------------------

# Weight carries the hierarchy and hue only adds to it: the name and the
# headings are the two coloured things, and both are bold as well. The depth is
# pinned so the two hues are the 256-colour cells whatever terminal runs this.
_B=$'\033[1m' _M=$'\033[38;5;247m' _I=$'\033[3m' _R=$'\033[0m'
_P=$'\033[38;5;208m' _A=$'\033[38;5;110m'
_out=$(_render FORCE_COLOR=1 TERM=xterm-256color -- $_FULL)
_lines=("${(@f)_out}")

assert_eq "name bold in primary, summary muted" \
  "${_P}${_B}tmp${_R}${_M} · temporary file manager${_R}" "$_lines[1]"
assert_eq "heading bold in accent" "${_A}${_B}Usage${_R}" "$_lines[3]"
assert_eq "mode label muted, what is typed bold, placeholders muted italic" \
  "  ${_M}direct${_R}       ${_B}tmp ${_R}${_M}${_I}<command>${_R}${_B} ${_R}${_M}${_I}[options]${_R}" "$_lines[4]"
assert_eq "note muted" \
  "  ${_M}interactive${_R}  ${_B}tmp${_R}${_M} · opens a picker${_R}" "$_lines[5]"
assert_eq "term bold, description plain" \
  "  ${_B}open${_R}        open tmp folder in Finder" "$_lines[8]"
assert_eq "example bold, its note muted" \
  "  ${_B}tmp clean --dry-run${_R}${_M} · list what would be trashed${_R}" "$_lines[17]"
assert_eq "See line muted" "${_M}See ambre tools --help${_R}" "$_lines[20]"

_out2=$(_render FORCE_COLOR=1 TERM=xterm-256color -- --name=x --direct="x [-d <dir>]" --no-help-row)
assert_contains "brackets of an optional part muted, its flag bold" \
  "${_M}[${_R}${_B}-d ${_R}${_M}${_I}<dir>${_R}${_M}]${_R}" "$_out2"

_hue=$'\033\\[[0-9;]*(3[0-9]|4[0-9]|9[0-9]|10[0-9])[;m]'
# The muted grey is furniture, not a hue: it is set aside before counting.
_greyless=${_out//"$_M"/}
_hues=$(print -r -- "$_greyless" | grep -cE "$_hue" || true)
assert_eq "hue on the name and the four headings, nowhere else" "5" "${_hues:-0}"
_thin=$(print -r -- "$_greyless" | grep -E "$_hue" | grep -cvE "${_hue}"$'[0-9;]*m?\033\\[1m' || true)
assert_eq "every hue is bold too" "0" "${_thin:-0}"

_out16=$(_render FORCE_COLOR=1 TERM=dumb -- $_FULL)
assert_eq "16 colours: same characters" "$(<"$_FIX/full.txt")" "$(strip_ansi "$_out16")"
assert_contains "16 colours: the heading is still bold" $'m\033[1mUsage' "$_out16"
assert_eq "colour changes no visible character" "$(<"$_FIX/full.txt")" "$(strip_ansi "$_out")"

_out=$(_render FORCE_COLOR=1 NO_COLOR=1 -- $_FULL)
assert_contains "FORCE_COLOR outranks NO_COLOR, as everywhere else" "$_B" "$_out"

# ---------------------------------------------------------------------------
_t_section "arguments"
# ---------------------------------------------------------------------------

_render -- --summary="no name" > "$_TMP/out" 2> "$_TMP/err"; _code=$?
assert_eq "missing --name exits 1" "1" "$_code"
assert_eq "and prints nothing on stdout" "" "$(<"$_TMP/out")"
assert_contains "and says why on stderr" "usage needs --name=<cmd>" "$(<"$_TMP/err")"

_render -- --name= > /dev/null 2>&1
assert_eq "an empty --name is missing too" "1" "$?"

_render -- --name=x --optoin="-y|yes" > "$_TMP/out" 2> "$_TMP/err"; _code=$?
assert_eq "an unknown argument exits 1" "1" "$_code"
assert_contains "and is named" "unknown argument '--optoin=-y|yes'" "$(<"$_TMP/err")"
assert_eq "with nothing on stdout" "" "$(<"$_TMP/out")"

_render -- --name=x --row="a|b" > /dev/null 2> "$_TMP/err"
assert_eq "--row without a --group exits 1" "1" "$?"
assert_contains "and says what it needs" "--row needs a --group before it" "$(<"$_TMP/err")"

_out=$(_render -- --name=x --option="-y, --yes  |  do not ask" --no-help-row)
assert_contains "spaces around the first pipe are dropped" "  -y, --yes   do not ask" "$_out"

_out=$(_render -- --name=x --command="status" --no-help-row)
assert_eq "a term with no description has no trailing space" "  status" "${${(f)_out}[-1]}"

_out=$(_render -- --name=x --see="See also: y --help" --no-help-row)
assert_eq "--see already starting with See is not doubled" "See also: y --help" "${${(f)_out}[-1]}"

_out=$(_render -- --name=x --option='-e|keeps \n and \t and %s as written' --no-help-row)
assert_contains "backslashes and percent signs are not interpreted" \
  '  -e          keeps \n and \t and %s as written' "$_out"

_out=$(_render SHUI_QUIET=1 -- $_FULL)
assert_eq "SHUI_QUIET silences it, like every one-shot component" "" "$_out"

_out=$(_render -- --help)
assert_contains "shui usage --help describes the flags" "--interactive" "$_out"

_t_results
