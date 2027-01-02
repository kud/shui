#!/usr/bin/env zsh
#
# A shui command leaves its caller's variables alone.
# shui runs inside the caller's shell, so a helper that returns through REPLY, a
# pattern that fills match, or a loop variable with no `local` writes straight
# into the script that called it. `shui message error` did: a caller that kept a
# suggestion in REPLY printed the error's icon in its place.
# Every command of the dispatcher is run here the way a caller runs it, and no
# variable or shell option outside shui's own namespace may differ afterwards.
# The one exception is by contract: `shui timeline secret` hands the line back
# in REPLY.
# Run: zsh tests/test-caller-vars.zsh
#

SHUI_DIR="${0:A:h}/.."
source "${0:A:h}/_harness.zsh"

_t_title "test-caller-vars"

_CMD="${0:A:h}/support/caller-vars-command.zsh"
setopt extended_glob

# name<TAB>code. The name is the dispatcher command the probe exercises; a
# command may have several. Text is invented.
_PROBES=(
  $'bold\tshui bold Text'
  $'dim\tshui dim Text'
  $'italic\tshui italic Text'
  $'underline\tshui underline Text'
  $'text\tshui text success Text'
  $'success\tshui success Saved'
  $'error\tshui error Failed'
  $'warning\tshui warning Careful'
  $'info\tshui info Note'
  $'message\tshui message success Saved'
  $'message\tshui message error Failed'
  $'message\tshui message warning Careful'
  $'message\tshui message info Note'
  $'message\tshui message muted Quiet'
  $'success-simple\tshui success-simple Saved 1'
  $'error-simple\tshui error-simple Failed'
  $'warning-simple\tshui warning-simple Careful'
  $'info-simple\tshui info-simple Note'
  $'muted\tshui muted Quiet'
  $'section\tshui section Title'
  $'subtitle\tshui subtitle Title'
  $'subsection\tshui subsection Title'
  $'divider\tshui divider --char=- --width=10'
  $'hr\tshui hr'
  $'spacer\tshui spacer 2'
  $'center-text\tshui center-text Middle'
  $'fence\tshui fence label --color=info'
  $'quote\tshui quote --label=Title one two'
  $'quote\tshui quote run -- true'
  $'quote\tshui quote run --pipe -- false'
  $'quote\tshui quote end ok Saved'
  $'quote\tshui quote end fail Failed --code=1'
  $'screen\tshui screen Title -- true'
  $'screen\tshui screen active'
  $'screen\tshui screen receipt "a line"'
  $'timer-start\tshui timer-start'
  $'timer-end\tshui timer-start; shui timer-end build'
  $'badge\tshui badge success ok'
  $'badge\tshui badge prod prod'
  $'pill\tshui pill info tag'
  $'pill\tshui pill 208 tag'
  $'box\tshui box --title=Title "one\\ntwo"'
  $'banner\tshui banner info Title "second line"'
  $'table\tshui table "Name|Age" "Alice|30" "Bob|4"'
  $'row\tshui row success added NAME "stored"'
  $'headline\tshui headline --pill=success:ok done name note'
  $'headline\tshui headline running name -- true'
  $'lead\tshui lead --tag=source --hint=hint text'
  $'fields\tshui fields "label\\tvalue\\ttag" "" "other"'
  $'kv\tshui kv "Name|value" "Other|more"'
  $'list\tshui list --label=Items one two'
  $'tally\tshui tally ok:2 failed:1'
  $'usage\tshui usage --name=tmp --summary=Summary --direct="tmp <command> [options]" --interactive="tmp|opens a picker" --command="add|adds one" --option="-x, --extra|more" --group=Other --row="term|description" --example="tmp add|a note" --see=docs --width=40'
  $'progress\tshui progress 3 10 --label=Building'
  $'progress\tshui progress 3 10 --inline'
  $'spinner\tshui spinner --success=Built building -- true'
  $'spinner\tshui spinner --fail=Broke building -- false'
  $'spinner-tick\tshui spinner-tick 1 building'
  $'spinner-clear\tshui spinner-clear'
  $'task-start\tshui task-start Start'
  $'task-done\tshui task-done Done'
  $'final-success\tshui final-success Shipped'
  $'final-fail\tshui final-fail Broken'
  $'title\tshui title Text'
  $'title-action\tshui title-action Build target'
  $'title-install\tshui title-install target'
  $'title-update\tshui title-update target'
  $'set-total-steps\tshui set-total-steps 2'
  $'next-step\tshui set-total-steps 2; shui next-step Build'
  $'timeline\tshui timeline start Title --steps="a:First|b:Second"; shui timeline step First --id=a -- true; shui timeline step Second --id=b --detail -- print hello; shui timeline note noted; shui timeline raw "one\\ntwo"; shui timeline plan "c:Third"; shui timeline step Third --id=c -- false; shui timeline end done "three steps"'
  $'timeline\tSHUI_QUIET=1 shui timeline step Quiet -- true'
  $'timeline\tshui timeline confirm Continue </dev/null'
  $'loader\tshui loader --duration=0 Loading'
  $'typewriter\tshui typewriter --delay=0 Text'
  $'fade-in\tshui fade-in --steps=1 Text'
  $'hide-cursor\tshui hide-cursor'
  $'show-cursor\tshui show-cursor'
  $'save-cursor\tshui save-cursor'
  $'restore-cursor\tshui restore-cursor'
  $'move-cursor\tshui move-cursor 1 1'
  $'clear-line\tshui clear-line'
  $'clear-below\tshui clear-below'
  $'cleanup\tshui cleanup'
  $'hyperlink\tshui hyperlink text https://example.com'
  $'print-link\tshui print-link text https://example.com'
  $'terminal-size\tshui terminal-size'
  $'debug\tSHUI_DEBUG=true shui debug message'
  $'debug-vars\tSHUI_DEBUG=true shui debug-vars HOME'
  $'debug-timing\tSHUI_DEBUG=true shui debug-timing 0 build'
  $'debug-command\tSHUI_DEBUG=true shui debug-command true'
  $'theme\tshui theme list'
  $'theme\tshui theme validate'
  $'version\tshui version'
  $'--version\tshui --version'
  $'-v\tshui -v'
  $'help\tshui help'
  $'--help\tshui --help'
  $'-h\tshui -h'
  $'confirm\tshui confirm Continue </dev/null'
  $'select\tshui select Pick one two </dev/null'
  $'radio\tshui radio Pick one two </dev/null'
  $'multiselect\tshui multiselect Pick one two </dev/null'
  $'tabs\tshui tabs Pick one two </dev/null'
  $'input\tshui input Name </dev/null'
  $'password\tshui password Secret </dev/null'
)

# ---------------------------------------------------------------------------
_t_section "every dispatcher command has a probe"
# ---------------------------------------------------------------------------

# Case labels inside shui()'s `case "$_shui_cmd" in`, split on |, as
# test-completion.zsh reads them.
_dispatch_cmds=("${(@f)$(
  awk '
    /^shui\(\) \{/{f=1}
    f && /case "\$_shui_cmd" in/{c=1; next}
    c && /^  esac/{c=0}
    c && /\)/{
      sub(/\).*/, "");
      gsub(/[ \t]/, "");
      n = split($0, a, "|");
      for (i = 1; i <= n; i++) if (a[i] != "*") print a[i]
    }
  ' "${SHUI_DIR}/shui.zsh"
)}")

# An empty list would let every check below pass on nothing.
if (( ${#_dispatch_cmds} > 60 )); then
  _t_pass "read ${#_dispatch_cmds} commands from the dispatcher"
else
  _t_fail "read only ${#_dispatch_cmds} commands from the dispatcher"
  _FAILURES+=("✗ dispatcher commands not read")
fi

_probed=("${(@)_PROBES%%$'\t'*}")
_missing=()
for _c in "${_dispatch_cmds[@]}"; do
  (( ${_probed[(Ie)$_c]} )) || _missing+=("$_c")
done
assert_eq "no command without a probe" "" "${(j: :)_missing}"

# ---------------------------------------------------------------------------
_t_section "the probe sees a change"
# ---------------------------------------------------------------------------

# The <<changed=…>> list out of what the probe printed.
_verdict() {
  local rest="${1##*<<changed=}"
  if [[ "$rest" == "$1" ]]; then print -r -- "no verdict: ${1[-200,-1]}"; return; fi
  print -r -- "${rest%%>>*}"
}

_run() {  # _run <code>
  _verdict "$(zsh -f "$_CMD" "$1" 2>&1 </dev/null)"
}

assert_eq "a write to REPLY" "REPLY" "$(_run 'REPLY=theirs')"
assert_eq "a new global" "leaked" "$(_run 'leaked=1')"
assert_eq "a regex match" "MATCH,MBEGIN,MEND" "$(_run '[[ abc =~ b ]]')"
assert_eq "a pattern's back-references" "match,mbegin,mend" \
  "$(_run '() { setopt local_options extended_glob; [[ abc == a(#b)(b)c ]] }')"
assert_eq "a shell option" "option:shwordsplit" "$(_run 'setopt sh_word_split')"
assert_eq "nothing, when nothing changes" "" "$(_run ': quiet')"

# ---------------------------------------------------------------------------
_t_section "no command changes a caller's variable or option"
# ---------------------------------------------------------------------------

for _p in "${_PROBES[@]}"; do
  assert_eq "${_p#*$'\t'}" "" "$(_run "${_p#*$'\t'}")"
done

# ---------------------------------------------------------------------------
_t_section "on a terminal"
# ---------------------------------------------------------------------------

zmodload zsh/zpty zsh/zselect

# _pty <code> [<prompt> <keys>] — the code runs on a pseudo-terminal, and the
# keys are typed once the prompt has been drawn. Sets _PTY to everything the
# terminal received.
_pty() {
  local code="$1" prompt="${2:-}" keys="${3:-}" chunk
  local -i waited=0 typed=0
  _PTY=""
  zpty -b _t_cv "stty rows 24 cols 80; zsh -f ${(q)_CMD} ${(q)code}; print -r -- \"<<end \$?>>\""
  while (( waited < 300 )); do
    zselect -t 10
    (( waited++ ))
    while zpty -r -t _t_cv chunk 2>/dev/null; do _PTY+=$chunk; done
    if (( ! typed )) && [[ -n "$keys" && "$_PTY" == *"$prompt"* ]]; then
      zselect -t 10
      zpty -w -n _t_cv "$keys"
      typed=1
    fi
    [[ "$_PTY" == *'<<end '[0-9]* ]] && break
  done
  zpty -d _t_cv
}

_pty 'shui confirm Continue' 'Continue [' $'y\r'
assert_eq "confirm, answered" "" "$(_verdict "$_PTY")"
_pty 'shui timeline start Title; shui timeline confirm Continue; shui timeline end done ok' 'Continue' y
assert_eq "timeline confirm, answered" "" "$(_verdict "$_PTY")"
_pty 'shui input Name' 'Name' $'Ada\r'
assert_eq "input, typed" "" "$(_verdict "$_PTY")"
_pty 'shui password Secret' 'Secret' $'hunter2\r'
assert_eq "password, typed" "" "$(_verdict "$_PTY")"
_pty 'shui select Pick one two' 'two' $'1\r'
assert_eq "select, chosen" "" "$(_verdict "$_PTY")"
_pty 'shui radio Pick one two' 'two' $'\r'
assert_eq "radio, chosen" "" "$(_verdict "$_PTY")"
_pty 'shui multiselect Pick one two' 'two' $' \r'
assert_eq "multiselect, chosen" "" "$(_verdict "$_PTY")"
_pty '() {
  local -a groups=("open:Exposed" "open:Exposed" "collapsed:Other")
  shui multiselect --columns="l:*:0,l:8:1" --header=$'"'"'Token\tProvider'"'"' --groups=groups \
    Pick $'"'"'E1\tE1\t{pill:qa}'"'"' $'"'"'E2\tE2\t{prod:prod}'"'"' $'"'"'O1\tO1\tnpm'"'"'
}' 'Exposed' $'j \r'
assert_eq "multiselect, grouped in columns" "" "$(_verdict "$_PTY")"
_pty 'shui tabs Pick one two' 'two' $'\r'
assert_eq "tabs, chosen" "" "$(_verdict "$_PTY")"
_pty 'shui screen enter --title=Title --footer="q quit"; shui screen frame --right=1/2; shui screen tick; shui screen clear; shui screen receipt done; shui screen leave'
assert_eq "the full screen, entered and left" "" "$(_verdict "$_PTY")"
_pty 'shui headline --live running name; shui headline --clear; shui headline running name -- true'
assert_eq "headline, live" "" "$(_verdict "$_PTY")"
_pty 'shui spinner building -- true; shui progress 3 10 --label=Building; shui loader --duration=0 Loading'
assert_eq "spinner, progress and loader" "" "$(_verdict "$_PTY")"

# The one command that answers through a variable.
_pty 'shui timeline start Title; shui timeline secret Token; shui timeline end done ok' 'Token' $'hunter2\r'
assert_eq "timeline secret changes REPLY and nothing else" "REPLY" "$(_verdict "$_PTY")"
assert_contains "timeline secret hands the line back in REPLY" "<<REPLY=hunter2>>" "$_PTY"

_t_results
