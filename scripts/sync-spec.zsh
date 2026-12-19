#!/usr/bin/env zsh
#
# Copies the CLI design system's tokens and the conformance cases of the
# components shui implements into tests/spec, at one tag, so the tests stay
# offline and a new spec version is one reviewable commit.
#
#   zsh scripts/sync-spec.zsh v0.1.0
#
emulate -L zsh
setopt err_exit

local tag="${1:?usage: zsh scripts/sync-spec.zsh <tag>}"
local -a components=(pill)
local root="${0:A:h}/.."
local target="$root/tests/spec"
local tmp=$(mktemp -d)

git -c advice.detachedHead=false clone --quiet --depth 1 --branch "$tag" https://github.com/kud/cli-design-system.git "$tmp/spec"

mkdir -p "$target"
cp "$tmp/spec/foundations/tokens.json" "$target/tokens.json"
local component
for component in $components; do
  mkdir -p "$target/$component/cases"
  # Replace the copy whole, so a case removed upstream goes too.
  command rm -f -- "$target/$component/cases/"*(N)
  cp "$tmp/spec/components/$component/cases/"* "$target/$component/cases/"
done
print -r -- "$tag" >| "$target/VERSION"

print -r -- "tests/spec: ${(j:, :)components} at kud/cli-design-system@$tag"
