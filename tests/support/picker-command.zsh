#!/usr/bin/env zsh
#
# The scripts behind tests/test-picker.zsh, run as real processes on a
# pseudo-terminal. Not a suite: `mise test` globs tests/*.zsh only.
#
#   picker-command.zsh inline|screen|resize|bind|resume|plain [extra flags…]
#
# Each prints <<rc=N>><<out=a,b>> once the picker returns. Rows: three
# exposed (E1..E3), two other values (O1, O2), two done (D1, D2).

source "${0:A:h}/../../shui.zsh"

rows=(
  $'E1\tE1\t{prod:prod}\tStripe'
  $'E2\tE2\t—\tSentry'
  $'E3\tE3\t{pill:qa}\tAcme'
  $'O1\tO1\t—\tnpm'
  $'O2\tO2\t—\tFigma'
  $'D1\tD1\t—\tGitHub'
  $'D2\tD2\t—\tVercel'
)
groups=(
  'open:Exposed' 'open:Exposed' 'open:Exposed'
  'collapsed:Other values' 'collapsed:Other values'
  'done:Done' 'done:Done'
)
ticked=()

_detail() { print -r -- "detail of $1"; print -r -- "second line of $1"; }
_footer() { print -r -- "enter rotate $#"; }

_pick() {
  local out
  local -i rc
  out=$(shui multiselect --columns='l:*:0,l:7:1,l:8:2' --header=$'Token\tEnv\tProvider' \
    --groups=groups --detail=_detail --footer=_footer "$@" "Rotate which?" "${rows[@]}")
  rc=$?
  print -r -- "<<rc=$rc>><<out=${(j:,:)${(f)out}}>>"
}

scenario="$1"
shift
case "$scenario" in
  inline)
    _pick "$@" ;;

  screen)
    shui screen enter --title="Picker" --footer="esc quit"
    _pick "$@"
    shui screen leave ;;

  # The window changes size while the picker waits on a key.
  resize)
    [[ "${1:-}" == --screen ]] && { shift; shui screen enter --title="Picker" --footer="esc quit"; }
    { sleep 0.6; stty rows 20 cols 50 </dev/tty } &!
    _pick "$@"
    shui screen leave ;;

  # A --bind key, then the picker again from the state it handed back.
  resume)
    out=$(shui multiselect --columns='l:*:0,l:7:1,l:8:2' --groups=groups --bind=v \
      "Rotate which?" "${rows[@]}")
    print -r -- "<<rc=$?>>"
    lines=("${(@f)out}")
    print -r -- "<<state=${lines[1]//$'\t'/|}>><<ids=${(j:,:)lines[2,-1]}>>"
    ticked=("${(@)lines[2,-1]}")
    _pick --selected=ticked --resume="${lines[1]}" ;;

  # A column list with no groups: one list, no headers, the new keys still on.
  plain)
    out=$(shui multiselect --columns='l:*:0,l:7:1' --bind=x "Pick" "${rows[@]}")
    print -r -- "<<rc=$?>><<out=${out//$'\t'/|}>>" ;;
esac
print -r -- "<<done>>"
