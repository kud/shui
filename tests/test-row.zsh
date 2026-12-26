#!/usr/bin/env zsh
#
# Tests for `shui row` — the streaming status row.
# Run: zsh tests/test-row.zsh
#

SHUI_DIR="${0:A:h}/.."
source "${0:A:h}/_harness.zsh"

export SHUI_ICONS=none
export SHUI_THEME=plain
source "${SHUI_DIR}/shui.zsh"

_t_title "test-row"

# ---------------------------------------------------------------------------
_t_section "syntax"
# ---------------------------------------------------------------------------

zsh -n "${SHUI_DIR}/src/components/row.zsh" 2>/dev/null
assert_exit_ok "zsh -n row.zsh" $?

# ---------------------------------------------------------------------------
_t_section "content"
# ---------------------------------------------------------------------------

out="$(strip_ansi "$(shui row success added GITHUB_TOKEN 'stored in the vault')")"
assert_contains "renders the tag"    "added" "$out"
assert_contains "renders the name"   "GITHUB_TOKEN" "$out"
assert_contains "renders the detail" "stored in the vault" "$out"

out="$(strip_ansi "$(shui row muted same MCP_JENKINS_URL)")"
assert_contains "detail is optional" "MCP_JENKINS_URL" "$out"

# ---------------------------------------------------------------------------
_t_section "column separation"
# ---------------------------------------------------------------------------

# Columns must stay columns for ANY input, not merely for tags that happen to be
# shorter than the width. Padding alone collapses to nothing when a value exactly
# fills its column, and does nothing at all when a value overflows it — so the
# component emits a literal separator rather than relying on width arithmetic.
out="$(strip_ansi "$(shui row success updated ATLASSIAN_BASE_URL 'x')")"
assert_not_contains "7-char tag does not touch the name" "updatedATLASSIAN" "$out"

out="$(strip_ansi "$(shui row warning differs NEO4J_QA_URI 'y')")"
assert_not_contains "differs does not touch the name" "differsNEO4J" "$out"

# Exactly the default width (9) — the case that collapses under padding alone.
out="$(strip_ansi "$(shui row muted untracked id_ed25519 'not in the vault')")"
assert_not_contains "9-char tag (== default width) does not touch the name" "untrackedid_ed25519" "$out"
assert_contains     "9-char tag is separated"                               "untracked id_ed25519" "$out"

# Beyond the width — no width setting can rescue this; only the separator can.
out="$(strip_ansi "$(shui row error CATASTROPHE id_ed25519 'boom')")"
assert_not_contains "over-long tag does not touch the name" "CATASTROPHEid_ed25519" "$out"

# A name at or beyond the column width must still be separated from the detail.
long_name="ABCDEFGHIJKLMNOPQRSTUVWXYZ012"   # 29 chars, beyond the 28 default
out="$(strip_ansi "$(shui row muted same "$long_name" 'detail here')")"
assert_not_contains "over-long name does not touch the detail" "012detail" "$out"

# Every tag in real use across `my`, short and long — none may touch the name.
# The invariant is separation, not a fixed gap: a short tag is padded out to the
# column and then separated, so the gap varies while "never touching" does not.
for t in same added new update updated differs skip FAILED attach attached restored write snapshots unchanged untracked; do
  out="$(strip_ansi "$(shui row muted "$t" SOME_KEY 'detail')")"
  assert_not_contains "tag '$t' never touches the name" "${t}SOME_KEY" "$out"
done

# ---------------------------------------------------------------------------
_t_section "variants"
# ---------------------------------------------------------------------------

for v in success error warning info muted; do
  shui row "$v" tag NAME detail >/dev/null 2>&1
  assert_exit_ok "variant '$v' is accepted" $?
done

shui row bogus tag NAME detail >/dev/null 2>&1
[[ $? -ne 0 ]] && _t_pass "unknown variant is rejected" || _t_fail "unknown variant is rejected"

# ---------------------------------------------------------------------------
_t_section "readable without colour"
# ---------------------------------------------------------------------------

# Colour only reinforces: the tag word must carry the meaning by itself, so the
# row still reads when piped, stripped, or unseen.
a="$(strip_ansi "$(shui row success added FOO)")"
b="$(strip_ansi "$(shui row warning differs FOO)")"
[[ "$a" != "$b" ]] && _t_pass "variants differ with colour stripped" \
                   || _t_fail "variants differ with colour stripped"

# ---------------------------------------------------------------------------
_t_section "width overrides"
# ---------------------------------------------------------------------------

out="$(strip_ansi "$(shui row --tag-width=4 --name-width=6 muted ok NAME detail)")"
assert_contains "custom widths still separate columns" "ok   NAME   detail" "$out"

# ---------------------------------------------------------------------------
_t_section "wrapping"
# ---------------------------------------------------------------------------

# A pipe has no edge: one row is one line, however long, as it always was.
long="stored in the vault, where it has always been and always will be"
out="$(strip_ansi "$(shui row success added GITHUB_TOKEN "$long")")"
assert_eq "a pipe is never wrapped" \
  "  added     GITHUB_TOKEN                 $long" "$out"

# The detail column starts at 2 + 9 + 1 + 28 + 1 = 41, so 80 columns leave 39.
out="$(strip_ansi "$(shui row --width=80 success added GITHUB_TOKEN "$long")")"
assert_eq "a detail breaks at a word and hangs under itself" \
  "  added     GITHUB_TOKEN                 stored in the vault, where it has
                                         always been and always will be" "$out"

out="$(strip_ansi "$(shui row --width=80 success added GITHUB_TOKEN 'stored in the vault')")"
assert_eq "a detail that fits is the line it always was" \
  "  added     GITHUB_TOKEN                 stored in the vault" "$out"

for w in 80 45 24; do
  widest=0
  for line in "${(@f)$(strip_ansi "$(shui row --width=$w --tag-width=1 --name-width=14 warning ! Vault "$long" --fix="see what acme status says once everything there is has been verified")")}"; do
    (( ${#line} > widest )) && widest=${#line}
  done
  (( widest <= w )) && _t_pass "no line runs past $w columns" \
                    || _t_fail "no line runs past $w columns (widest $widest)"
done

shui row --width=wide muted same NAME detail >/dev/null 2>&1
[[ $? -ne 0 ]] && _t_pass "--width wants a number" || _t_fail "--width wants a number"

# ---------------------------------------------------------------------------
_t_section "the fix"
# ---------------------------------------------------------------------------

out="$(strip_ansi "$(shui row --width=120 --tag-width=1 --name-width=14 warning ! 'Git identity' missing --fix='run: acme identity')")"
assert_eq "wide: the fix sits under the detail it answers" \
  "  ! Git identity   missing
                   → run: acme identity" "$out"

out="$(strip_ansi "$(shui row --tag-width=1 --name-width=14 warning ! 'Git identity' missing --fix='run: acme identity')")"
assert_eq "a pipe draws the wide form" \
  "  ! Git identity   missing
                   → run: acme identity" "$out"

out="$(strip_ansi "$(shui row --width=120 --tag-width=1 --name-width=14 warning ! Repos '2 unpushed' --fix='acme status --repos' --fix='then push them')")"
assert_eq "each fix takes its own line" \
  "  ! Repos          2 unpushed
                   → acme status --repos
                   → then push them" "$out"

# ---------------------------------------------------------------------------
_t_section "the detail as the news"
# ---------------------------------------------------------------------------

# The suite draws plain; colour needs a shell of its own that is told to paint.
# Each call prints MUTED, WARNING, ERROR and RESET on its first line, so the
# assertions name the roles and not their codes.
_painted() {
  env -u NO_COLOR -u SHUI_THEME FORCE_COLOR=1 TERM=xterm-256color zsh -fc \
    "source ${(q)SHUI_DIR}/shui.zsh; print -r -- \"\$SHUI_COLOR_MUTED|\$SHUI_COLOR_WARNING|\$SHUI_COLOR_ERROR|\$SHUI_RESET\"; $1"
}
_roles() { local -a c=("${(@s:|:)${1%%$'\n'*}}"); MUTED=$c[1] WARNING=$c[2] ERROR=$c[3] RESET=$c[4] }

out="$(_painted 'shui row warning ! Vault stale')"; _roles "$out"
[[ -n "$MUTED" && -n "$WARNING" && "$MUTED" != "$WARNING" ]] \
  && _t_pass "the painted shell has colours to tell apart" || _t_fail "the painted shell has colours to tell apart"
assert_contains "a detail is muted" "${MUTED}stale" "$out"
out="$(_painted 'shui row --detail=variant warning ! Vault stale')"
assert_contains "--detail=variant paints it in the variant's colour" "${WARNING}stale" "$out"
assert_not_contains "and no longer muted" "${MUTED}stale" "$out"
out="$(_painted "shui row --detail=variant --width=40 --tag-width=1 --name-width=14 error x Vault 'three of them are not in the vault at all'")"
assert_contains "a wrapped line keeps the colour" "${ERROR}in the vault at all" "$out"
out="$(_painted "shui row --width=120 --tag-width=1 --name-width=14 warning ! Vault stale --fix='run: acme backup'")"
assert_contains "a command is left bright, after a muted arrow and verb" "${MUTED}→ run: ${RESET}acme backup" "$out"
assert_eq "the text is the same either way" \
  "$(strip_ansi "$(shui row warning ! Vault stale)")" "$(strip_ansi "$(shui row --detail=variant warning ! Vault stale)")"
shui row --detail=loud warning ! Vault stale >/dev/null 2>&1
[[ $? -ne 0 ]] && _t_pass "--detail wants variant or muted" || _t_fail "--detail wants variant or muted"

# ---------------------------------------------------------------------------
_t_section "narrow form"
# ---------------------------------------------------------------------------

out="$(strip_ansi "$(shui row --width=45 --tag-width=1 --name-width=14 warning ! 'Git identity' missing --fix='run: acme identity')")"
assert_eq "under 60 columns the fix moves under the name" \
  "  ! Git identity   missing
    → run: acme identity" "$out"

assert_eq "the threshold is public" "60" "$SHUI_NARROW_COLUMNS"
out="$(strip_ansi "$(shui row --width=59 --tag-width=1 --name-width=14 muted - Vault ok --fix=x)")"
assert_contains "59 columns is narrow" $'\n    → x' "$out"
out="$(strip_ansi "$(shui row --width=60 --tag-width=1 --name-width=14 muted - Vault ok --fix=x)")"
assert_contains "60 columns is not" $'\n                   → x' "$out"

out="$(strip_ansi "$(shui row --width=45 --tag-width=1 --name-width=14 success + Repos '0 scanned, all of them pushed and clean')")"
assert_eq "a detail keeps its column while the column is worth having" \
  "  + Repos          0 scanned, all of them
                   pushed and clean" "$out"

# 30 columns leave the detail 11: under the least a wrapped column is worth.
out="$(strip_ansi "$(shui row --width=30 --tag-width=1 --name-width=14 success + Repos '0 scanned, all of them pushed and clean' --fix='run: acme status')")"
assert_eq "a detail column too narrow to read gives up its place" \
  "  + Repos
    0 scanned, all of them
    pushed and clean
    → run: acme status" "$out"

out="$(strip_ansi "$(shui row --width=30 --tag-width=1 --name-width=14 success + Repos clean)")"
assert_eq "a detail that fits stays beside its name at any width" \
  "  + Repos          clean" "$out"

out="$(strip_ansi "$(shui row --width=45 --tag-width=1 --name-width=14 info i Vault 'not checked' --fix='ask for it once the vault is unlocked and synced')")"
assert_eq "a long fix hangs under its own first word" \
  "  i Vault          not checked
    → ask for it once the vault is unlocked
      and synced" "$out"

out="$(strip_ansi "$(shui row --width=30 --tag-width=1 --name-width=14 info i Vault 'not checked' --fix='run: acme status --verify --against=vault')")"
assert_eq "a command is never broken: it is there to be copied" \
  "  i Vault          not checked
    → run: acme status --verify --against=vault" "$out"

_t_results
