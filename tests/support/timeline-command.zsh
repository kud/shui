#!/usr/bin/env zsh
#
# The commands behind tests/fixtures/timeline, run as real processes by
# tests/test-timeline.zsh. Not a suite: `mise test` globs tests/*.zsh only.
#
#   timeline-command.zsh release|commit|signing|stubborn
#
# CHECK=fail        the Check step fails, and gives its reason in one line
# BUILD=fail|slow   how the Build step behaves
# ENTER=y           Enter means yes at the question
# WAIT_FOR_TYPEAHEAD wait for readable terminal input before asking
# HOOK=0            no --on-interrupt function
# TREE=<file>       where slow commands write their process ids
# OLD_TRAP=<text>   an INT trap set before the timeline starts

source "${0:A:h}/../../shui.zsh"

[[ -n "${OLD_TRAP:-}" ]] && trap 'print -r -- "$OLD_TRAP"' INT

check() {
  [[ "${CHECK:-}" == fail ]] && { print -u2 '3 tests failed'; return 1 }
  print 'running'; print '212 tests'
}
publish() { : }
build() {
  case "${BUILD:-}" in
    fail) print -u2 'src/index.ts: missing export'; return 1 ;;
    slow) sleep 30 & print $! >>| "$TREE"; print $sysparams[pid] >>| "$TREE"; wait ;;
  esac
  print '4s'
}
stubborn() { trap '' INT TERM HUP; zmodload zsh/system; print $sysparams[pid] >>| "$TREE"; while :; do sleep 0.2; done }
sign() {
  local phrase
  printf 'Passphrase: ' >/dev/tty
  read -rs phrase </dev/tty
  printf '\n' >/dev/tty
  [[ "$phrase" == open ]]
}
interrupted() {
  [[ -n "${CLEANUP:-}" ]] && { print -r -- 'cleaning up'; sleep $CLEANUP }
  shui timeline end stopped 'Nothing was published.'
}

zmodload zsh/system
hook=(--on-interrupt=interrupted)
[[ "${HOOK:-}" == 0 ]] && hook=()

case "$1" in
  release)
    shui timeline start 'Release 1.4.0' --steps='Check|Build|Publish' $hook
    stop() { shui timeline end stopped 'Nothing was published.'; exit $1 }
    detail=(--detail)
    [[ "${BUILD:-}" == fail ]] && detail=()
    shui timeline step Check --detail -- check || stop $?
    shui timeline step Build $detail -- build || stop $?
    if [[ "${WAIT_FOR_TYPEAHEAD:-}" == 1 ]]; then
      # Synchronize with input already queued on the tty without consuming it.
      zmodload zsh/zselect && zselect -r -t 1000 0 </dev/tty || stop 1
    fi
    shui timeline confirm --default=${ENTER:-n} 'Publish 1.4.0?'
    case $? in
      0) ;;
      1) shui timeline end skipped 'Nothing was published.'; exit 0 ;;
      *)
        ending='Nothing was published.'
        [[ -t 1 ]] || ending+=' Re-run with --yes.'
        shui timeline end skipped "$ending"; exit 0 ;;
    esac
    shui timeline step Publish -- publish
    shui timeline end done '1.4.0 is published.'
    ;;
  commit)
    shui timeline start Commit --steps=Commit
    shui timeline note 'feat(parser): accept a trailing comma in every list

- keep the old error for a double comma, because scripts match on it
- see https://example.com/issues/a-very-long-address/that-cannot-fit/412'
    shui timeline raw 'hook: lint passed, 12 files checked, nothing to fix'
    shui timeline step Commit --detail -- print 1a2b3c4
    shui timeline end done '1 commit created.'
    ;;
  signing)
    shui timeline start 'Release 1.4.0' --steps='Sign'
    shui timeline step Sign --terminal -- sign
    code=$?
    shui timeline end done 'Signed.'
    exit $code
    ;;
  stubborn)
    shui timeline start 'Release 1.4.0' --steps='Build'
    shui timeline step Build -- stubborn
    ;;
esac
