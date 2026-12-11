#!/usr/bin/env zsh
#
# Tests for `shui kv`, `shui list` and `shui tally` — the summary blocks.
# Run: zsh tests/test-kv-list-tally.zsh
#

SHUI_DIR="${0:A:h}/.."
source "${0:A:h}/_harness.zsh"

export SHUI_ICONS=ascii
export SHUI_THEME=default
source "${SHUI_DIR}/shui.zsh"

_t_title "test-kv-list-tally"

# ---------------------------------------------------------------------------
_t_section "syntax"
# ---------------------------------------------------------------------------

for _f in state kv list tally; do
  zsh -n "${SHUI_DIR}/src/components/${_f}.zsh" 2>/dev/null
  assert_exit_ok "zsh -n ${_f}.zsh" $?
done

# ---------------------------------------------------------------------------
_t_section "kv"
# ---------------------------------------------------------------------------

out="$(strip_ansi "$(shui kv Profile default-release 'Sync folder' '~/pCloud')")"
assert_eq "values align to the longest key" \
  "  Profile      default-release
  Sync folder  ~/pCloud" "$out"

out="$(strip_ansi "$(shui kv --indent=0 --key-width=3 Key v)")"
assert_eq "--indent and --key-width" "Key  v" "$out"

# A key longer than --key-width must still be separated from its value.
out="$(strip_ansi "$(shui kv --key-width=2 Longkey v)")"
assert_contains "an overflowing key keeps its gap" "Longkey  v" "$out"

out="$(shui kv Key "$(shui badge success OK)")"
assert_contains "values may carry escapes" "OK" "$(strip_ansi "$out")"

shui kv lonely 2>/dev/null
assert_eq "an odd argument count exits 1" "1" "$?"

shui kv --indent=x a b 2>/dev/null
assert_eq "a non-numeric --indent exits 1" "1" "$?"

assert_eq "no pairs prints nothing" "" "$(shui kv)"

# The key is muted and the value is not: the value is what you read.
raw="$(shui kv Key Value)"
assert_contains     "key is muted"        "${SHUI_COLOR_MUTED}Key${SHUI_RESET}" "$raw"
assert_not_contains "value is not muted"  "${SHUI_COLOR_MUTED}Value"            "$raw"

# ---------------------------------------------------------------------------
_t_section "list"
# ---------------------------------------------------------------------------

out="$(strip_ansi "$(shui list node bun)")"
assert_eq "plain items get a bullet" "  - node
  - bun" "$out"

out="$(strip_ansi "$(shui list --state=error --label='casks failed' firefox zoom)")"
assert_eq "a label adds a header with shape, word and count" \
  "  x casks failed (2)
    - firefox
    - zoom" "$out"

out="$(strip_ansi "$(shui list --state=warning stale)")"
assert_eq "without a label, each item carries the state shape" "  ! stale" "$out"

assert_eq "an empty list prints nothing, header included" "" \
  "$(shui list --state=error --label='casks failed')"

out="$(strip_ansi "$(shui list -- --not-a-flag)")"
assert_contains "-- ends flag parsing" "--not-a-flag" "$out"

shui list --state=nope a 2>/dev/null
assert_eq "an unknown state exits 1" "1" "$?"

# ---------------------------------------------------------------------------
_t_section "tally"
# ---------------------------------------------------------------------------

out="$(strip_ansi "$(shui tally success:3:new warning:1:'left as-is' error:0:failed)")"
assert_eq "shape, count and word per segment; zeros dropped" \
  "+ 3 new, ! 1 left as-is" "$out"

out="$(strip_ansi "$(shui tally --zero success:3:new error:0:failed)")"
assert_eq "--zero keeps zero segments" "+ 3 new, x 0 failed" "$out"

out="$(strip_ansi "$(shui tally success:0:new error:0:failed)")"
assert_eq "all zero prints the empty text" "nothing to do" "$out"

out="$(strip_ansi "$(shui tally --empty='all in sync' --indent=2 success:0:new)")"
assert_eq "--empty and --indent" "  all in sync" "$out"

out="$(strip_ansi "$(shui tally info:1:'note: see above')")"
assert_eq "a word may contain colons" "i 1 note: see above" "$out"

shui tally success:3 2>/dev/null
assert_eq "a segment without a word exits 1" "1" "$?"

shui tally success:many:new 2>/dev/null
assert_eq "a non-numeric count exits 1" "1" "$?"

shui tally bogus:1:x 2>/dev/null
assert_eq "an unknown state exits 1" "1" "$?"

# ---------------------------------------------------------------------------
_t_section "no colour, no icons: the word still carries the state"
# ---------------------------------------------------------------------------

out="$(env -u FORCE_COLOR NO_COLOR=1 SHUI_ICONS=none zsh -c "
  source '${SHUI_DIR}/shui.zsh'
  shui tally success:3:new error:2:failed
  shui list --state=error --label='casks failed' firefox
  shui kv Key Value
")"
assert_not_contains "NO_COLOR emits no escape" $'\e[' "$out"
assert_contains "tally keeps count and word"  "3 new · 2 failed" "$out"
assert_contains "list keeps the label"        "casks failed (1)" "$out"
assert_contains "blank bullet falls back"     "    - firefox"    "$out"

out="$(env -u FORCE_COLOR -u NO_COLOR zsh -c "
  source '${SHUI_DIR}/shui.zsh'
  shui tally success:1:new; shui list a; shui kv k v
" | cat)"
assert_contains     "a pipe still prints the content" "1 new" "$out"
assert_not_contains "a pipe emits no escape"          $'\e[' "$out"

_t_results
