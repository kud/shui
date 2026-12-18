#!/usr/bin/env zsh
#
# bin/release.sh refuses to tag when CHANGELOG.md has no section for the
# computed version: release.yml requires one, and the tag is already pushed by
# the time it fails. Runs the script from a scratch repo with a stub `svu`.
#
# Run: zsh tests/test-release.zsh
#

SHUI_DIR="${0:A:h}/.."
source "${0:A:h}/_harness.zsh"

_t_title "test-release"

tmp="$(mktemp -d)"
trap 'command rm -rf "$tmp"' EXIT

mkdir -p "$tmp/repo/bin" "$tmp/stub"
cp "${SHUI_DIR}/bin/release.sh" "$tmp/repo/bin/release.sh"
print -r -- '#!/bin/sh
echo v9.9.9' >| "$tmp/stub/svu"
chmod +x "$tmp/stub/svu"

git -C "$tmp/repo" init -q
git -C "$tmp/repo" config user.email t@example.com
git -C "$tmp/repo" config user.name t
print -r -- 'SHUI_VERSION="9.9.8"' >| "$tmp/repo/shui.zsh"
print -r -- '9.9.8' >| "$tmp/repo/VERSION"
print -r -- '## [9.9.8] — 2026-01-01' >| "$tmp/repo/CHANGELOG.md"
git -C "$tmp/repo" add .
git -C "$tmp/repo" commit -q -m init
git -C "$tmp/repo" tag v9.9.8

_run() { PATH="$tmp/stub:$PATH" zsh "$tmp/repo/bin/release.sh" "$@" 2>&1; print -r -- "rc=$?"; }

_t_section "no CHANGELOG section for the next version"
out="$(_run patch)"
assert_contains "refuses with a clear message" "no [9.9.9] section" "$out"
assert_contains "exits non-zero" "rc=1" "$out"
assert_eq "VERSION untouched" "9.9.8" "$(<"$tmp/repo/VERSION")"

out="$(_run patch --dry-run)"
assert_contains "dry run refuses too" "no [9.9.9] section" "$out"

_t_section "CHANGELOG section present"
print -r -- '## [9.9.9] — 2026-01-02' >> "$tmp/repo/CHANGELOG.md"
out="$(_run patch --dry-run)"
assert_contains "dry run proceeds" "nothing written" "$out"
assert_contains "exits zero" "rc=0" "$out"

_t_results
