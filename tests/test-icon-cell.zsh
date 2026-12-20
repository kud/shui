#!/usr/bin/env zsh
#
# An empty glyph takes its cell with it.
# SHUI_ICONS=none blanks every icon. Components that put an icon before a label
# used to keep the gutter anyway — `shui success Saved` printed " Saved", one
# column in, behind a cell that was not there. With no glyph there must be no
# cell and no gutter; with a glyph nothing changes.
# Run: zsh tests/test-icon-cell.zsh
#

SHUI_DIR="${0:A:h}/.."
source "${0:A:h}/_harness.zsh"

_t_title "test-icon-cell"

# One fresh shell per icon set, colour off, stderr folded in: error and warning
# write there.
_with() {  # _with <icon set> <zsh code>
  env -u FORCE_COLOR NO_COLOR=1 SHUI_ICONS="$1" \
    zsh -fc "source '${SHUI_DIR}/shui.zsh'; $2" 2>&1
}

# ---------------------------------------------------------------------------
_t_section "SHUI_ICONS=none — the label starts the line"
# ---------------------------------------------------------------------------

assert_eq "success"          "Saved"   "$(_with none 'shui success Saved')"
assert_eq "error"            "Failed"  "$(_with none 'shui error Failed')"
assert_eq "warning"          "Careful" "$(_with none 'shui warning Careful')"
assert_eq "info"             "Note"    "$(_with none 'shui info Note')"
for _type in success error warning info; do
  assert_eq "message ${_type}" "Text" "$(_with none "shui message ${_type} Text")"
done
assert_eq "task-start"       "Start"   "$(_with none 'shui task-start Start')"
assert_eq "task-done"        "Done"    "$(_with none 'shui task-done Done')"
assert_eq "subsection"       "Item"    "$(_with none 'shui subsection Item')"
assert_eq "next-step: one space after the counter" "[1/2] Build" \
  "$(_with none 'shui set-total-steps 2; shui next-step Build')"

_out=$(_with none 'shui final-success Shipped')
assert_eq "final-success: the two-space indent, nothing more" "  Shipped" "${${(f)_out}[2]}"
_out=$(_with none 'shui final-fail Broken')
assert_eq "final-fail: the two-space indent, nothing more" "  Broken" "${${(f)_out}[2]}"

_out=$(_with none 'shui spinner --success=Built building -- true')
assert_eq "spinner, success line" "Built" "${_out##*$'\033[K'}"
_out=$(_with none 'shui spinner --fail=Broke building -- false')
assert_eq "spinner, failure line" "Broke" "${_out##*$'\033[K'}"

_out=$(_with none 'shui banner info Title "second line"')
_lines=("${(@f)_out}")
assert_eq "banner: title two columns from the bar"      "▌  Title"       "$_lines[3]"
assert_eq "banner: later lines follow the title in"     "▌  second line" "$_lines[4]"

# ---------------------------------------------------------------------------
_t_section "a glyph present — nothing moves"
# ---------------------------------------------------------------------------

assert_eq "success"    "+ Saved"   "$(_with ascii 'shui success Saved')"
assert_eq "error"      "x Failed"  "$(_with ascii 'shui error Failed')"
assert_eq "warning"    "! Careful" "$(_with ascii 'shui warning Careful')"
assert_eq "info"       "i Note"    "$(_with ascii 'shui info Note')"
assert_eq "task-start" "-> Start"  "$(_with ascii 'shui task-start Start')"
assert_eq "task-done"  "+ Done"    "$(_with ascii 'shui task-done Done')"
assert_eq "subsection" "- Item"    "$(_with ascii 'shui subsection Item')"
assert_eq "next-step"  "[1/2] -> Build" \
  "$(_with ascii 'shui set-total-steps 2; shui next-step Build')"
_out=$(_with ascii 'shui final-success Shipped')
assert_eq "final-success" "  +  Shipped" "${${(f)_out}[2]}"
_out=$(_with ascii 'shui banner info Title "second line"')
_lines=("${(@f)_out}")
assert_eq "banner title"            "▌  i  Title"       "$_lines[3]"
assert_eq "banner continuation"     "▌     second line" "$_lines[4]"

# ---------------------------------------------------------------------------
_t_section "one glyph empty in an otherwise full set"
# ---------------------------------------------------------------------------

# A theme or a caller may blank a single token; the cell goes for that one only.
_out=$(_with ascii 'SHUI_ICON_INFO=""; shui info Note; shui success Saved')
assert_eq "the blanked one has no cell, the other keeps its own" $'Note\n+ Saved' "$_out"

# ---------------------------------------------------------------------------
_t_section "with colour"
# ---------------------------------------------------------------------------

_out=$(env FORCE_COLOR=1 SHUI_ICONS=none zsh -fc "source '${SHUI_DIR}/shui.zsh'; shui success Saved")
assert_eq "no glyph: no colour pair wrapped around nothing" "Saved" "$_out"
_out=$(env FORCE_COLOR=1 SHUI_ICONS=ascii zsh -fc "source '${SHUI_DIR}/shui.zsh'; shui success Saved")
_want=$(env FORCE_COLOR=1 SHUI_ICONS=ascii zsh -fc "source '${SHUI_DIR}/shui.zsh'; print -rn -- \$SHUI_COLOR_SUCCESS")
assert_contains "the success role is a colour" $'\033[' "$_want"
assert_eq "a glyph keeps its colour, the success role" "${_want}+"$'\033[0m Saved' "$_out"

# ---------------------------------------------------------------------------
_t_section "row has no icon cell"
# ---------------------------------------------------------------------------

assert_eq "row is the same under none and ascii" \
  "$(_with ascii 'shui row success added NAME detail')" \
  "$(_with none  'shui row success added NAME detail')"

_t_results
