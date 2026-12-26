#!/usr/bin/env zsh
#
# The script behind tests/test-caller-vars.zsh. Not a suite: `mise test` globs
# tests/*.zsh only.
#
#   caller-vars-command.zsh '<zsh code>'
#
# Runs the code in this shell, the way a caller runs a shui command, and prints
# <<changed=name,name>> naming every variable and shell option of the caller
# that is not as it was. shui's own namespace (SHUI_*, _SHUI_*, _shui_*) is its
# to change. The eight variables zsh functions hand results back through hold a
# sentinel first, so a write that happens to restore the old value still shows.

source "${0:A:h}/../../shui.zsh"

_cv_snapshot() {
  local _cv_n _cv_v
  for _cv_n in ${(ok)parameters}; do
    [[ $_cv_n == (SHUI_*|_SHUI_*|_shui_*|_cv_*|*_functions) ]] && continue
    [[ ${parameters[$_cv_n]} == *special* ]] && continue
    case ${parameters[$_cv_n]} in
      association*) _cv_v="${(Pkvj:,:)_cv_n}" ;;
      *)            _cv_v="${(Pj:,:)_cv_n}" ;;
    esac
    print -r -- "$_cv_n=${(qqqq)_cv_v}"
  done
  for _cv_n in ${(ok)options}; do print -r -- "option:$_cv_n=${options[$_cv_n]}"; done
}

REPLY=caller reply=(caller) MATCH=caller MBEGIN=7 MEND=8
match=(caller) mbegin=(7) mend=(8)

_cv_before=$(_cv_snapshot)
eval "$1"
_cv_after=$(_cv_snapshot)

typeset -aU _cv_changed
for _cv_line in ${(f)"$(diff <(print -r -- "$_cv_before") <(print -r -- "$_cv_after"))"}; do
  [[ $_cv_line == [\<\>]\ * ]] && _cv_changed+=("${${_cv_line#? }%%=*}")
done
print -r -- "<<changed=${(j:,:)_cv_changed}>><<REPLY=${REPLY}>>"
