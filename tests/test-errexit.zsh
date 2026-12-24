#!/usr/bin/env zsh
#
# shui loads in a caller that runs `set -euo pipefail`. An arithmetic command
# whose last value is 0 returns 1, which such a caller takes as fatal: it stops
# with nothing printed, and only in a terminal, since no colour is computed
# through a pipe. Every depth and theme is loaded, each reaching other branches.
# Run: zsh tests/test-errexit.zsh
#

SHUI_DIR="${0:A:h}/.."
source "${0:A:h}/_harness.zsh"

_t_title "strict callers"

# _load_strict <colours> <theme> — `tput` answers with that many colours.
_load_strict() {
  zsh -fc '
    tput() { [[ $1 == colors ]] && print -r -- '"$1"' || print 80 }
    set -euo pipefail
    export FORCE_COLOR=1 SHUI_ICONS=none SHUI_THEME='"$2"'
    source "$1/shui.zsh"
    shui subtitle Title; shui subsection Part; shui muted quiet
    shui message info note; shui message success done; shui spacer
    print loaded
  ' strict "$SHUI_DIR" 2>&1
}

_t_section "set -euo pipefail"
for _theme in default minimal plain; do
  for _colours in 256 16 8; do
    assert_contains "$_theme theme loads at $_colours colours" "loaded" "$(_load_strict $_colours $_theme)"
  done
done

_t_section "bright 16-colour indices"
_out=$(zsh -fc 'export FORCE_COLOR=1; source "$1/shui.zsh"
  _shui_role_sgr muted 38 16; print -rn -- "${(V)REPLY} "
  _shui_role_sgr muted 48 16; print -r -- "${(V)REPLY}"' sgr "$SHUI_DIR")
assert_eq "index 8 is 90 in front and 100 behind" '^[[90m ^[[100m' "$_out"

_t_results
