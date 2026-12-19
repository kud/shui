#!/usr/bin/env zsh
#
# Tests for the record card: `shui headline`, `shui lead`, `shui fields`.
# Run: zsh tests/test-card.zsh
#

SHUI_DIR="${0:A:h}/.."
source "${0:A:h}/_harness.zsh"

export SHUI_ICONS=none
export SHUI_THEME=plain
unset FORCE_COLOR
source "${SHUI_DIR}/shui.zsh"

T=$'\t'
_t_title "test-card"

# ---------------------------------------------------------------------------
_t_section "syntax"
# ---------------------------------------------------------------------------

zsh -n "${SHUI_DIR}/src/components/card.zsh" 2>/dev/null
assert_exit_ok "zsh -n card.zsh" $?

# ---------------------------------------------------------------------------
_t_section "headline"
# ---------------------------------------------------------------------------

out="$(shui headline done API_TOKEN)"
assert_eq "done: glyph and name" "✓  API_TOKEN" "$out"

out="$(shui headline --pill=accent:linked --pill=warning:'expires in 9d' done API_TOKEN 'read just now')"
assert_eq "pills read as [text] without colour, note last" \
  "✓  API_TOKEN  [linked]  [expires in 9d]  read just now" "$out"

assert_eq "skipped" "-  EMPTY" "$(shui headline skipped EMPTY)"
assert_eq "failed"  "✗  BROKEN" "$(shui headline failed BROKEN)"

out="$(shui headline --live --frame=3 running API_TOKEN 'Reading…')"
assert_eq "live: clears the line, no newline" $'\r\e[2K⠸  API_TOKEN  Reading…' "$out"

assert_eq "--clear wipes the line" $'\r\e[2K' "$(shui headline --clear)"

shui headline bogus X 2>/dev/null
assert_eq "unknown state fails" "1" "$?"

out="$(shui headline running API_TOKEN 'Reading…' -- print -r -- payload 2>/dev/null)"
assert_eq "-- cmd: stdout is the command's alone" "payload" "$out"

shui headline running X note -- false 2>/dev/null
assert_eq "-- cmd: exit code passes through" "1" "$?"

# ---------------------------------------------------------------------------
_t_section "lead"
# ---------------------------------------------------------------------------

out="$(shui lead --tag=config.yml --hint='Rotate MAIN to change both.' 'Linked to MAIN, reads its token')"
assert_eq "arrow, text, tag, hint under the text" \
  "   → Linked to MAIN, reads its token  · config.yml
     Rotate MAIN to change both." "$out"

out="$(_shui_timeline_cols() { _SHUI_TIMELINE_COLS=24 }; shui lead --tag=config.yml 'Linked to MAIN, reads its token')"
assert_contains "narrow: wraps under the text" "     reads its token" "$out"
assert_contains "narrow: the tag keeps its own line" "     · config.yml" "$out"

# ---------------------------------------------------------------------------
_t_section "fields"
# ---------------------------------------------------------------------------

out="$(shui fields "schema${T}api-token${T}attribute" "provider${T}acme${T}config.yml" "" "owner${T}" "access${T}")"
assert_eq "aligned tags, unset folded" \
  "   schema    api-token  · attribute
   provider  acme       · config.yml

   not set   owner, access" "$out"

out="$(shui fields "a${T}1" "" "" "b${T}2" "")"
assert_eq "doubled and trailing gaps collapse" "   a  1

   b  2" "$out"

out="$(shui fields --unset= "a${T}1" "b${T}")"
assert_eq "--unset= drops the folded line" "   a  1" "$out"

out="$(shui fields --unset=missing --indent=0 "a${T}1" "b${T}")"
assert_contains "--unset renames the folded line" "missing  b" "$out"

long="${(l:40::x:)}"
out="$(shui fields "a${T}short${T}t1" "b${T}${long}${T}t2")"
assert_contains "the tag column is capped: a long value pushes only its own tag" \
  "${long}  · t2" "$out"
assert_contains "short values align at the cap" "short${(l:27:)}  · t1" "$out"

out="$(_shui_timeline_cols() { _SHUI_TIMELINE_COLS=60 }; shui fields "rotate${T}regenerate the token, then paste the new value into the vault${T}config.yml")"
assert_contains "wraps inside the value column" $'\n           ' "$out"
lines=("${(@f)out}")
for l in "${lines[@]}"; do
  (( ${#l} <= 60 )) || _t_fail "line wider than 60: '$l'"
done
_t_pass "every line fits 60 columns"
assert_contains "tag stays on the first line" "· config.yml" "${lines[1]}"

out="$(_shui_timeline_cols() { _SHUI_TIMELINE_COLS=28 }; shui fields "rotate${T}regenerate the token${T}config.yml")"
lines=("${(@f)out}")
assert_eq "too narrow: the tag drops below the value" "           · config.yml" "${lines[-1]}"

out="$(shui fields "a_very_long_label_name_here${T}1")"
assert_contains "labels cap at 16 with an ellipsis" "a_very_long_lab…  1" "$out"

_t_results
