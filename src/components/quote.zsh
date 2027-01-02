#!/usr/bin/env zsh
#
# shui quote — a gutter in front of words that are not the app's own: a static
# block, a command line with its live output, and the line that ends it.
#
# Everything here runs in the caller's shell, sometimes under `set -eu`, and in
# --plain mode the command runs inside these very functions: the locals carry a
# prefix so that a function it calls never sees one in place of its own.

typeset -g _SHUI_QUOTE_HELPER="${${(%):-%x}:A:h}/quote.pl"
typeset -g _SHUI_QUOTE_SCRIPT=/usr/bin/script
# Narrower than this, a gutter costs more than it says.
typeset -gi _SHUI_QUOTE_MIN_COLS=24

_shui_quote() {
  case "${1:-}" in
    run) shift; _shui_quote_run "$@" ;;
    end) shift; _shui_quote_end "$@" ;;
    *)   _shui_quote_static "$@" ;;
  esac
}

# Sets REPLY to the gutter with its indent and trailing space; with `bare`, to
# the same without the space, for an empty row.
_shui_quote_gutter() {
  local mark=$'\xe2\x94\x86'
  if [[ ${_SHUI_ICONS:-} == ascii || ${_SHUI_THEME:-} == plain ]] || (( ! ${_SHUI_UTF8:-0} )); then
    mark=':'
  fi
  REPLY="  ${SHUI_COLOR_DIM:-}${mark}${SHUI_COLOR_DIM:+${SHUI_RESET}}"
  [[ ${1:-} == bare ]] || REPLY+=' '
  return 0
}

# _shui_quote_rows <cols> <colour> <line…>: each line behind the gutter, broken
# at a word when <cols> is above 0. A line carrying escape codes goes through the
# helper, which wraps without cutting one; with no perl it is left whole.
_shui_quote_rows() {
  local -i _shui_q_cols=$1
  local _shui_q_colour=$2 _shui_q_line _shui_q_part _shui_q_gutter _shui_q_bare REPLY
  local -a reply
  shift 2
  _shui_quote_gutter; _shui_q_gutter=$REPLY
  _shui_quote_gutter bare; _shui_q_bare=$REPLY
  for _shui_q_line in "$@"; do
    if [[ -z $_shui_q_line ]]; then
      print -r -- "$_shui_q_bare"
      continue
    fi
    if (( _shui_q_cols > 4 && $+commands[perl] )) && [[ $_shui_q_line == *$'\e'* ]]; then
      print -rn -- "${_shui_q_colour}${_shui_q_line}" |
        command perl "$_SHUI_QUOTE_HELPER" filter $(( _shui_q_cols - 4 )) "$_shui_q_gutter" "$_shui_q_bare" $'\n'
      continue
    fi
    reply=("$_shui_q_line")
    if (( _shui_q_cols > 0 )) && [[ $_shui_q_line != *$'\e'* ]]; then
      _shui_timeline_wrap $(( _shui_q_cols > 5 ? _shui_q_cols - 4 : 1 )) "$_shui_q_line"
    fi
    for _shui_q_part in "${reply[@]}"; do
      print -r -- "${_shui_q_gutter}${_shui_q_colour}${_shui_q_part}${_shui_q_colour:+${SHUI_RESET}}"
    done
  done
}

# shui quote [--label=<text>] [--] [line…|-]
_shui_quote_static() {
  local _shui_q_label="" _shui_q_stdin=0 REPLY
  local -a _shui_q_body=() _shui_q_text
  local -i _shui_q_cols
  while (( $# )); do
    case "$1" in
      --label=*) _shui_q_label="${1#--label=}"; shift ;;
      --) shift; break ;;
      -)  _shui_q_stdin=1; shift ;;
      *)  break ;;
    esac
  done
  for REPLY in "$@"; do _shui_q_body+=("${(@ps:\n:)REPLY}"); done
  # Stdin only when asked for: inside `while read` it belongs to the loop.
  if (( _shui_q_stdin )); then
    while IFS= read -r REPLY || [[ -n $REPLY ]]; do _shui_q_body+=("$REPLY"); done
  fi

  _shui_cols_of 1; _shui_q_cols=$REPLY
  if [[ -n $_shui_q_label ]]; then
    _shui_q_text=("${(@ps:\n:)_shui_q_label}")
    _shui_quote_rows $_shui_q_cols "${SHUI_COLOR_DIM:-}" "${_shui_q_text[@]}"
  fi
  (( ${#_shui_q_body} )) &&
    _shui_quote_rows $_shui_q_cols "${SHUI_COLOR_SECONDARY:-}" "${_shui_q_body[@]}"
  return 0
}

# shui quote end ok|warn|fail <message> [--code=<n>]
_shui_quote_end() {
  local _shui_q_state="${1:-}" _shui_q_message="" _shui_q_code="" _shui_q_icon _shui_q_colour _shui_q_text="" REPLY
  local -a reply
  local -i _shui_q_fd=1 _shui_q_i
  (( $# )) && shift
  while (( $# )); do
    case "$1" in
      --code=*) _shui_q_code="${1#--code=}"; shift ;;
      --) shift; _shui_q_message="$*"; break ;;
      *)  _shui_q_message="$1"; shift ;;
    esac
  done
  case "$_shui_q_state" in
    ok)   _shui_q_icon=$SHUI_ICON_SUCCESS _shui_q_colour=$SHUI_COLOR_SUCCESS _shui_q_text=${SHUI_COLOR_MUTED:-} ;;
    warn) _shui_q_icon=$SHUI_ICON_WARNING _shui_q_colour=$SHUI_COLOR_WARNING _shui_q_fd=2 ;;
    fail) _shui_q_icon=$SHUI_ICON_ERROR   _shui_q_colour=$SHUI_COLOR_ERROR   _shui_q_fd=2 ;;
    *) print -ru2 -- "shui quote end: expected ok, warn or fail, got '${_shui_q_state}'"; return 2 ;;
  esac
  if [[ -n $_shui_q_code ]]; then
    if [[ ${_SHUI_ICONS:-} == ascii || ${_SHUI_THEME:-} == plain ]] || (( ! ${_SHUI_UTF8:-0} )); then
      _shui_q_message+=" - exit ${_shui_q_code}"
    else
      _shui_q_message+=$' \xc2\xb7 exit '"${_shui_q_code}"
    fi
  fi
  _shui_icon_cell "$_shui_q_colour" "$_shui_q_icon"
  local _shui_q_cell=$REPLY
  _shui_cols_of $_shui_q_fd
  _shui_wrap_hang $REPLY "$_shui_q_cell" "$_shui_q_message"
  for (( _shui_q_i = 1; _shui_q_i <= ${#reply}; _shui_q_i++ )); do
    REPLY=${reply[_shui_q_i]}
    if [[ -n $_shui_q_text ]]; then
      if (( _shui_q_i == 1 )); then
        REPLY="${_shui_q_cell}${_shui_q_text}${REPLY#"$_shui_q_cell"}${SHUI_RESET}"
      else
        REPLY="${_shui_q_text}${REPLY}${SHUI_RESET}"
      fi
    fi
    print -r -u $_shui_q_fd -- "$REPLY"
  done
  return 0
}

# shui quote run [--label=<text>] [--plain|--pipe] -- <command> [args…]
_shui_quote_run() {
  local _shui_q_label="" _shui_q_mode=auto _shui_q_labelled=0 REPLY
  while (( $# )); do
    case "$1" in
      --label=*) _shui_q_label="${1#--label=}" _shui_q_labelled=1; shift ;;
      --plain)   _shui_q_mode=plain; shift ;;
      --pipe)    _shui_q_mode=pipe; shift ;;
      --) shift; break ;;
      *) break ;;
    esac
  done
  if (( ! $# )); then
    print -ru2 -- "usage: shui quote run [--label=<text>] [--plain|--pipe] -- <command> [args…]"
    return 2
  fi
  (( _shui_q_labelled )) || _shui_q_label="${(j: :)@}"
  [[ -n $_shui_q_label ]] && _shui_quote_static --label="$_shui_q_label"

  _shui_quote_mode "$_shui_q_mode" "$1"
  case $REPLY in
    pipe) _shui_quote_pipe "$@" ;;
    pty)
      local -i _shui_q_rc=0 _shui_q_interrupted=0
      _shui_quote_pty "$@" || _shui_q_rc=$?
      # Ctrl-C went into the inner terminal: send it on to everyone it was
      # meant for, this script and whatever called it. Sent from here, once the
      # traps _shui_quote_pty set are gone and the caller's own are back.
      (( _shui_q_interrupted )) && kill -INT 0
      return $_shui_q_rc
      ;;
    *) "$@" ;;
  esac
}

# Sets REPLY to how this command can be run: pty, pipe or plain. Plain leaves it
# on the real terminal, in this shell, which is always safe.
_shui_quote_mode() {
  local _shui_q_want=$1 _shui_q_cmd=$2
  local -a reply
  REPLY=plain
  [[ $_shui_q_want != plain ]] || return 0
  [[ -t 1 && -t 2 && ${TERM:-dumb} != dumb ]] || return 0
  (( $+commands[perl] )) && [[ -r $_SHUI_QUOTE_HELPER ]] || return 0
  _shui_tty_size
  (( reply[2] >= _SHUI_QUOTE_MIN_COLS )) || return 0
  if [[ $_shui_q_want == pipe ]]; then
    REPLY=pipe
    return 0
  fi
  # A function or a builtin only exists in this shell, out of script's reach.
  (( $+functions[$_shui_q_cmd] || $+builtins[$_shui_q_cmd] )) && return 0
  [[ -n ${commands[$_shui_q_cmd]:-} || ( $_shui_q_cmd == */* && -x $_shui_q_cmd ) ]] || return 0
  # BSD script only: util-linux takes the command another way.
  [[ $OSTYPE == darwin* && -x $_SHUI_QUOTE_SCRIPT ]] || return 0
  command perl "$_SHUI_QUOTE_HELPER" fg 2>/dev/null || return 0
  REPLY=pty
  return 0
}

# A function, on request: a subshell piped through the gutter. Its output is no
# longer a terminal, and nothing it sets survives.
_shui_quote_pipe() {
  local _shui_q_gutter _shui_q_bare REPLY
  local -a reply
  local -i _shui_q_width
  _shui_quote_gutter; _shui_q_gutter=$REPLY
  _shui_quote_gutter bare; _shui_q_bare=$REPLY
  _shui_tty_size
  _shui_q_width=$(( reply[2] - 4 ))
  { COLUMNS=$_shui_q_width; "$@" } 2>&1 |
    command perl "$_SHUI_QUOTE_HELPER" filter $_shui_q_width "$_shui_q_gutter" "$_shui_q_bare" $'\n'
  return ${pipestatus[1]}
}

# An external command in a pseudo-terminal four columns narrower, so it keeps
# its colours and live progress. The keyboard goes with it, so a question it was
# not expected to ask can still be read and answered.
_shui_quote_pty() {
  setopt localoptions localtraps noerrexit noerrreturn nopipefail
  local _shui_q_gutter _shui_q_bare _shui_q_stty _shui_q_keep=- REPLY
  local -a reply
  local -i _shui_q_width _shui_q_rows
  local -a _shui_q_status
  _shui_quote_gutter; _shui_q_gutter=$REPLY
  _shui_quote_gutter bare; _shui_q_bare=$REPLY
  _shui_tty_size
  _shui_q_rows=$reply[1] _shui_q_width=$(( reply[2] - 4 ))
  # Stdin redirected by the caller stays the command's stdin, handed over on 3.
  [[ -t 0 ]] || _shui_q_keep=3
  _shui_q_stty=$(stty -g </dev/tty 2>/dev/null)
  # A signal sent from outside reaches this shell and script, not the command:
  # put the terminal back, then let it take its course.
  trap "stty ${(q)_shui_q_stty} </dev/tty 2>/dev/null; trap - INT; kill -INT \$\$" INT
  trap "stty ${(q)_shui_q_stty} </dev/tty 2>/dev/null; trap - TERM; kill -TERM \$\$" TERM
  trap "stty ${(q)_shui_q_stty} </dev/tty 2>/dev/null; trap - HUP; kill -HUP \$\$" HUP

  "$_SHUI_QUOTE_SCRIPT" -q /dev/null \
    "${commands[perl]}" "$_SHUI_QUOTE_HELPER" child $_shui_q_width $_shui_q_rows $_shui_q_keep -- "$@" \
    3<&0 </dev/tty |
    command perl "$_SHUI_QUOTE_HELPER" filter $_shui_q_width "$_shui_q_gutter" "$_shui_q_bare" $'\r\n'
  _shui_q_status=($pipestatus)

  [[ -n $_shui_q_stty ]] && stty "$_shui_q_stty" </dev/tty 2>/dev/null
  trap - INT TERM HUP
  # _shui_q_interrupted is _shui_quote_run's: the filter heard a Ctrl-C.
  (( _shui_q_status[2] == 3 )) && _shui_q_interrupted=1
  return $_shui_q_status[1]
}
