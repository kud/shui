#!/usr/bin/env zsh
#
# scripts/check-spec-first.mjs: every shui command has an entry in the spec's
# implementations.json, or is a legacy gap in spec-allowlist.txt, a list that
# only shrinks. Fixtures are throwaway repos under mktemp. CI also runs the
# check itself (mise run check:spec); here it needs node, skipped without it.
# Run: zsh tests/test-spec-first.zsh
#

SHUI_DIR="${0:A:h}/.."
source "${0:A:h}/_harness.zsh"

_t_title "test-spec-first"

if (( ! $+commands[node] )); then
  print -r -- "    (node not found: spec-first check skipped)"
  _t_results
  return 0 2>/dev/null || exit 0
fi

_CHECK="$SHUI_DIR/scripts/check-spec-first.mjs"
_ROOTS=()
trap 'for _r in $_ROOTS; do command rm -rf -- "$_r"; done' EXIT

# _fixture <labels> [components json] [spec] [version] [allowlist…]
_fixture() {
  local root=$(mktemp -d)
  _ROOTS+=("$root")
  mkdir -p "$root/tests/spec"
  {
    print -r -- 'shui() {'
    print -r -- '  case "$_shui_cmd" in'
    local label
    for label in ${(s: :)1}; do print -r -- "    ${label})  _x ;;"; done
    print -r -- '    version|--version|-v) echo ;;'
    print -r -- '    *) echo "unknown command" ;;'
    print -r -- '  esac'
    print -r -- '}'
  } >| "$root/shui.zsh"
  print -r -- "{\"spec\": \"${3:-0.2.0}\", \"implementations\": {\"shui\": {\"components\": ${2:-[\"pill\"]}}}}" >| "$root/tests/spec/implementations.json"
  print -r -- "${4:-v0.2.0}" >| "$root/tests/spec/VERSION"
  if (( $# > 4 )); then
    print -r -- "# legacy" >| "$root/spec-allowlist.txt"
    print -rl -- "${@[5,-1]}" >> "$root/spec-allowlist.txt"
  fi
  REPLY=$root
}

_t_section "this repository"

out=$(node "$_CHECK" 2>&1); code=$?
assert_exit_ok "shui passes its own check" $code
assert_contains "reports the count" "Spec first:" "$out"

_t_section "fixtures"

_fixture "pill bold|dim" '["pill"]' 0.2.0 v0.2.0 bold dim
out=$(node "$_CHECK" --root "$REPLY" 2>&1)
assert_exit_ok "specified or allowlisted commands pass; flag forms and plumbing are skipped" $?

_fixture "pill toast" '["pill"]'
out=$(node "$_CHECK" --root "$REPLY" 2>&1); code=$?
assert_eq "an unspecified command fails" 1 $code
assert_contains "it names the command" "  toast" "$out"
assert_contains "it says to spec it first" "kud/cli-design-system first" "$out"

_fixture "pill" '["pill"]' 0.2.0 v0.2.0 pill
out=$(node "$_CHECK" --root "$REPLY" 2>&1); code=$?
assert_eq "an allowlisted command the spec now covers fails" 1 $code
assert_contains "it says to remove it" "Remove it from spec-allowlist.txt" "$out"

_fixture "pill" '["pill"]' 0.2.0 v0.2.0 toast
out=$(node "$_CHECK" --root "$REPLY" 2>&1); code=$?
assert_eq "an allowlisted command no longer dispatched fails" 1 $code
assert_contains "it names it" "No longer dispatched" "$out"

_fixture "pill" '["pill"]' 0.2.0 v0.4.0
out=$(node "$_CHECK" --root "$REPLY" 2>&1); code=$?
assert_eq "a vendored spec at another tag than VERSION fails" 1 $code
assert_contains "it says to re-sync" "sync-spec.zsh v0.4.0" "$out"

_t_results
