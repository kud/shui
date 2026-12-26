#!/usr/bin/env zsh

_shui_timer_start() {
  _SHUI_TIMER_START=$SECONDS
}

_shui_timer_end() {
  local label="${1:?Usage: shui timer-end <label>}"
  local _elapsed=$(( SECONDS - ${_SHUI_TIMER_START:-$SECONDS} ))
  local _time
  if (( _elapsed < 60 )); then
    _time="${_elapsed}s"
  else
    _time="$(( _elapsed / 60 ))m $(( _elapsed % 60 ))s"
  fi
  _shui_message_simple muted "⏱ ${label} · ${_time}" 0
  unset _SHUI_TIMER_START
}

_shui_screen() {
  local title="$1" label; shift
  if [[ "$1" == "--label" ]]; then
    label="$2"; shift 2
  else
    label="$title"
  fi
  [[ "$1" == "--" ]] && shift

  local _start=$SECONDS
  _shui_layout section -- "$title"
  "$@"
  local _exit=$?

  local _elapsed=$(( SECONDS - _start ))
  local _time
  if (( _elapsed < 60 )); then
    _time="${_elapsed}s"
  else
    _time="$(( _elapsed / 60 ))m $(( _elapsed % 60 ))s"
  fi

  _shui_message_simple muted "⏱ ${label} · ${_time}" 1
  return $_exit
}

# ── full screen ──────────────────────────────────────────────────────────────
#
# shui screen enter|frame|clear|tick|receipt|leave|active
#
# The alternate screen, with a top bar on row 1 and a footer bar on the last
# row, and between them a scroll region (DECSTBM) for the body, so every other
# component prints into the body unchanged: a line printed at the bottom of the
# body scrolls the body, never the bars. One empty row sits between each bar and
# the body.
#
# One restore path, whichever way the script ends: `leave`, `exit`, the end of
# the script (zshexit), INT or TERM. It resets the scroll region, shows the
# cursor, leaves the alternate screen, then prints the queued receipt lines in
# the main buffer, where they stay. It runs once: a second call does nothing.
#
# Not a terminal, TERM=dumb or SHUI_NO_SCREEN=1: every call does nothing and the
# output stays inline; a receipt line is printed at once.

typeset -gi _SHUI_SCREEN_ON=0 _SHUI_SCREEN_LEVEL=0 _SHUI_SCREEN_FD=-1
typeset -gi _SHUI_SCREEN_ROWS=0 _SHUI_SCREEN_COLS=0 _SHUI_SCREEN_RESIZED=0
typeset -g _SHUI_SCREEN_TITLE="" _SHUI_SCREEN_RIGHT="" _SHUI_SCREEN_FOOTER=""
typeset -ga _SHUI_SCREEN_RECEIPT=()
typeset -gA _SHUI_SCREEN_OLD_FUNCTION=() _SHUI_SCREEN_OLD_TRAP=()

# `shui screen <title> -- <command>` is the older section runner above; a first
# word from this list, not followed by `--` or `--label`, is the full screen;
# `receipt` takes `--` as the end of its options, so only `--label` sends it back.
_shui_screen_dispatch() {
  case "${1:-}" in
    receipt)
      if [[ "${2:-}" != --label ]]; then
        _shui_screen_cmd "$@"
        return
      fi ;;
    enter|frame|clear|tick|leave|active)
      if [[ "${2:-}" != -- && "${2:-}" != --label ]]; then
        _shui_screen_cmd "$@"
        return
      fi ;;
  esac
  _shui_screen "$@"
}

_shui_screen_cmd() {
  local sub="${1:-}"
  (( $# )) && shift
  case "$sub" in
    enter)   _shui_screen_enter   "$@" ;;
    frame)   _shui_screen_frame   "$@" ;;
    clear)   _shui_screen_clear        ;;
    tick)    _shui_screen_tick         ;;
    receipt) _shui_screen_receipt "$@" ;;
    leave)   _shui_screen_leave        ;;
    active)  _shui_screen_active       ;;
    *)
      printf 'Usage: shui screen enter|frame|clear|tick|receipt|leave|active\n' >&2
      return 1 ;;
  esac
}

# Up, here or in the shell that entered it: a subshell such as $(shui radio …)
# draws in the same body, so it sizes itself to it and redraws the frame too.
_shui_screen_active() {
  (( _SHUI_SCREEN_ON ))
}

# Up, and this is the shell that entered it: only that one queues the receipt
# and leaves.
_shui_screen_owner() {
  (( _SHUI_SCREEN_ON && ZSH_SUBSHELL == _SHUI_SCREEN_LEVEL ))
}

_shui_screen_wanted() {
  [[ -t 1 ]] || return 1
  [[ "${TERM:-}" != dumb ]] || return 1
  [[ -z "${SHUI_NO_SCREEN:-}" || "${SHUI_NO_SCREEN}" == 0 ]]
}

# --title=, --right=, --footer= into the frame's variables. Text is drawn plain:
# escape sequences are dropped, so a bar is one row of a known width.
_shui_screen_options() {
  local arg
  for arg in "$@"; do
    case "$arg" in
      --title=*)  _SHUI_SCREEN_TITLE="${arg#--title=}" ;;
      --right=*)  _SHUI_SCREEN_RIGHT="${arg#--right=}" ;;
      --footer=*) _SHUI_SCREEN_FOOTER="${arg#--footer=}" ;;
      *)
        printf "shui screen: unknown option '%s'\n" "$arg" >&2
        return 1 ;;
    esac
  done
}

_shui_screen_enter() {
  emulate -L zsh
  setopt no_local_traps

  if _shui_screen_active; then
    _shui_screen_frame "$@"
    return
  fi
  _SHUI_SCREEN_TITLE="" _SHUI_SCREEN_RIGHT="" _SHUI_SCREEN_FOOTER=""
  _shui_screen_options "$@" || return 1
  _shui_screen_wanted || return 0

  local -a reply
  local fd
  exec {fd}>&1 || return 0
  _SHUI_SCREEN_FD=$fd
  _SHUI_SCREEN_ON=1
  _SHUI_SCREEN_LEVEL=$ZSH_SUBSHELL
  _SHUI_SCREEN_RECEIPT=()

  _shui_screen_save_trap INT
  _shui_screen_save_trap TERM
  TRAPINT()  { _shui_screen_signal INT 130; return 130 }
  TRAPTERM() { _shui_screen_signal TERM 143; return 143 }
  (( ${zshexit_functions[(Ie)_shui_screen_leave]} )) || zshexit_functions+=(_shui_screen_leave)

  printf '\e[?1049h\e[H\e[2J' >&$_SHUI_SCREEN_FD
  _shui_screen_real_size
  _SHUI_SCREEN_ROWS=$reply[1] _SHUI_SCREEN_COLS=$reply[2]
  _shui_screen_draw
  _shui_screen_home
}

_shui_screen_frame() {
  emulate -L zsh
  _shui_screen_options "$@" || return 1
  _shui_screen_active || return 0
  printf '\e7' >&$_SHUI_SCREEN_FD
  _shui_screen_draw
  printf '\e8' >&$_SHUI_SCREEN_FD
}

# The body emptied, the cursor on its first row. The bars stay.
_shui_screen_clear() {
  emulate -L zsh
  _shui_screen_active || return 0
  local -a reply
  local -i row
  _shui_screen_layout
  for (( row = reply[1]; row <= reply[2]; row++ )); do
    printf '\e[%d;1H\e[2K' $row >&$_SHUI_SCREEN_FD
  done
  _shui_screen_home
}

# Redraws the frame when the window has changed size, and does nothing
# otherwise. zsh holds SIGWINCH back while it waits in `read`, so a trap would
# hear of a resize too late: a loop that waits for keys calls this on each tick
# of a `read -t`. shui's own key reader and the timeline's live line already do.
_shui_screen_tick() {
  emulate -L zsh
  _shui_screen_active || return 0
  local -a reply
  _shui_screen_real_size || return 0
  (( reply[1] == _SHUI_SCREEN_ROWS && reply[2] == _SHUI_SCREEN_COLS )) && return 0
  _SHUI_SCREEN_ROWS=$reply[1] _SHUI_SCREEN_COLS=$reply[2]
  _SHUI_SCREEN_RESIZED=1
  printf '\e7' >&$_SHUI_SCREEN_FD
  _shui_screen_draw
  printf '\e8' >&$_SHUI_SCREEN_FD
}

# One raw byte from the terminal, the frame redrawn on every tenth of a second
# spent waiting. A read that gives up long before its timeout found the terminal
# closed: 1, as a plain `read` would. Sets REPLY. With $1 set to 1, a redraw
# of the frame ends the wait too, with REPLY=resize.
_shui_screen_wait_key() {
  emulate -L zsh
  zmodload zsh/datetime 2>/dev/null
  local c
  local -F started
  while true; do
    started=$EPOCHREALTIME
    if IFS= read -rk1 -t 0.1 c </dev/tty; then
      REPLY="$c"
      return 0
    fi
    (( EPOCHREALTIME - started < 0.05 )) && return 1
    _SHUI_SCREEN_RESIZED=0
    _shui_screen_tick
    if (( ${1:-0} && _SHUI_SCREEN_RESIZED )); then
      REPLY=resize
      return 0
    fi
  done
}

# A line to print in the main buffer once the screen is left, the way fzf and
# lazygit leave their result. With no screen up it is printed now. A subshell
# cannot queue one for the shell that entered the screen: 1, and nothing kept.
#
# --clear empties the queue first, so a script can keep its receipt current as
# it goes (`receipt --clear -- "3 done"`), and a Ctrl-C at any point leaves the
# latest one. With no screen up, --clear alone prints nothing.
_shui_screen_receipt() {
  local -a reply
  if [[ "${1:-}" == --clear ]]; then
    shift
    _shui_screen_owner && _SHUI_SCREEN_RECEIPT=()
    [[ "${1:-}" == -- ]] && shift
    (( $# )) || { _shui_screen_active && ! _shui_screen_owner && return 1; return 0; }
    set -- -- "$@"
  fi
  _shui_positional "$@"
  if _shui_screen_owner; then
    _SHUI_SCREEN_RECEIPT+=("${reply[@]}")
  elif _shui_screen_active; then
    return 1
  else
    (( ${#reply} )) && print -rl -- "${reply[@]}"
  fi
  return 0
}

# The one restore path: `leave`, zshexit, and the INT and TERM traps all end
# here. Safe to call twice, and from a subshell, which it leaves alone.
_shui_screen_leave() {
  emulate -L zsh
  setopt no_local_traps
  _shui_screen_owner || return 0
  _SHUI_SCREEN_ON=0

  local fd=$_SHUI_SCREEN_FD line
  printf '\e[r\e[?25h\e[?1049l' >&$fd 2>/dev/null
  _shui_screen_restore_trap INT
  _shui_screen_restore_trap TERM
  zshexit_functions=(${zshexit_functions:#_shui_screen_leave})
  for line in "${_SHUI_SCREEN_RECEIPT[@]}"; do
    print -r -- "$line" >&$fd 2>/dev/null
  done
  _SHUI_SCREEN_RECEIPT=()
  exec {fd}>&-
  _SHUI_SCREEN_FD=-1
  return 0
}

# Not under `emulate`, so the caller's own handler runs with the caller's options.
_shui_screen_signal() {
  local sig="$1" code="$2"
  # Subshells inherit the trap; only the shell that entered the screen leaves it.
  (( ZSH_SUBSHELL == _SHUI_SCREEN_LEVEL )) || exit $code
  _shui_screen_leave
  # The handler the caller had before `enter` is back in place: let it decide.
  if (( $+functions[TRAP$sig] )); then
    "TRAP$sig" $(( code - 128 ))
  elif [[ -n "${_SHUI_SCREEN_OLD_TRAP[$sig]:-}" ]]; then
    eval "${_SHUI_SCREEN_OLD_TRAP[$sig]}"
  fi
  # At a prompt, exit would close the terminal.
  [[ -o interactive ]] || exit $code
}

# The caller's handler for $1, a TRAP<sig> function or a `trap` string, kept for
# _shui_screen_restore_trap. `trap` prints nothing inside $(…), so its list goes
# through a private file.
_shui_screen_save_trap() {
  emulate -L zsh
  local sig="$1" file out chunk all=""
  _SHUI_SCREEN_OLD_FUNCTION[$sig]="${functions[TRAP$sig]:-}"
  _SHUI_SCREEN_OLD_TRAP[$sig]=""
  [[ -n "${_SHUI_SCREEN_OLD_FUNCTION[$sig]}" ]] && return 0

  zmodload zsh/system 2>/dev/null && zmodload -F zsh/files b:zf_rm 2>/dev/null || return 0
  file="${TMPDIR:-/tmp}/shui-screen-$$-$RANDOM$RANDOM"
  sysopen -w -m 600 -o creat,excl,cloexec -u out "$file" 2>/dev/null || return 0
  trap >&$out
  exec {out}>&-
  if sysopen -r -o cloexec -u out "$file" 2>/dev/null; then
    while sysread -i $out chunk; do all+="$chunk"; done
    exec {out}<&-
  fi
  zf_rm -f "$file"
  local -a words=(${(z)all})
  local -i i
  for (( i = 1; i <= $#words - 3; i++ )); do
    [[ "${words[i]}" == trap && "${words[i+1]}" == -- && "${words[i+3]}" == "$sig" ]] &&
      _SHUI_SCREEN_OLD_TRAP[$sig]="${(Q)words[i+2]}"
  done
  return 0
}

_shui_screen_restore_trap() {
  local sig="$1"
  trap - "$sig"
  if [[ -n "${_SHUI_SCREEN_OLD_FUNCTION[$sig]:-}" ]]; then
    functions[TRAP$sig]="${_SHUI_SCREEN_OLD_FUNCTION[$sig]}"
  elif [[ -n "${_SHUI_SCREEN_OLD_TRAP[$sig]:-}" ]]; then
    trap "${_SHUI_SCREEN_OLD_TRAP[$sig]}" "$sig"
  fi
}

# The window's own rows and columns, whatever _shui_tty_size reports to the
# components (the body's, while the screen is up). Sets reply; 24 by 80 and 1
# when the terminal cannot be asked, which a redraw must not take for a resize.
_shui_screen_real_size() {
  local size
  { size=$(stty size </dev/tty) } 2>/dev/null
  reply=(${=size})
  (( ${#reply} == 2 && reply[1] > 0 && reply[2] > 0 )) && return 0
  reply=(24 80)
  return 1
}

# The body's first and last rows, and whether there are bars at all: under six
# rows the whole window is body. Sets reply=(top bottom bars).
_shui_screen_layout() {
  local -i rows=${_SHUI_SCREEN_ROWS:-24}
  if (( rows < 6 )); then
    reply=(1 $rows 0)
  else
    reply=(3 $(( rows - 2 )) 1)
  fi
}

# The body's height, which _shui_tty_size reports while the screen is up, so a
# list sizes itself to the body and never climbs into the top bar. Sets REPLY.
_shui_screen_body_rows() {
  local -a reply
  _shui_screen_layout
  REPLY=$(( reply[2] - reply[1] + 1 ))
}

_shui_screen_home() {
  local -a reply
  _shui_screen_layout
  printf '\e[%d;1H' $reply[1] >&$_SHUI_SCREEN_FD
}

# Bars, the empty rows around the body, and the scroll region. Setting the region
# sends the cursor home, so callers that keep the cursor wrap this in \e7 … \e8.
_shui_screen_draw() {
  local -a reply
  local -i rows=$_SHUI_SCREEN_ROWS top bottom
  _shui_screen_layout
  top=$reply[1] bottom=$reply[2]
  printf '\e[r' >&$_SHUI_SCREEN_FD
  if (( reply[3] )); then
    _shui_screen_bar 1 "$_SHUI_SCREEN_TITLE" "$_SHUI_SCREEN_RIGHT" title
    printf '\e[2;1H\e[0m\e[2K\e[%d;1H\e[2K' $(( rows - 1 )) >&$_SHUI_SCREEN_FD
    _shui_screen_bar $rows "$_SHUI_SCREEN_FOOTER" "" footer
  fi
  printf '\e[%d;%dr' $top $bottom >&$_SHUI_SCREEN_FD
}

# _shui_screen_bar <row> <left> <right> title|footer
# One full-width row: the left text, then the right text against the right edge,
# the right one cut first when both do not fit. A solid bar in colour; without
# colour, plain text, the title in bold.
#
# Text on the bar takes the spec's bar pair (v0.5.0, system.md Bars), which
# reach 4.5:1 on track 236 where dim 245 does not: the title in bar, bold; on the
# right, a step indicator, the step marked ▸ in bar and the rest in barMuted; in
# the footer, each key hint ("key words", hints two spaces apart) has its key in
# bar and its words in barMuted.
_shui_screen_bar() {
  local -i row=$1 cols=$_SHUI_SCREEN_COLS room gap
  local kind="$4" left right REPLY bg="" fg="" quiet="" lead="" reset=$'\e[0m'
  _shui_plain "$2"; left="$REPLY"
  _shui_plain "$3"; right="$REPLY"

  if (( _SHUI_COLOR_DEPTH > 0 )); then
    bg=$(_shui_bg_color "48;5;236" "100")
    fg=$SHUI_COLOR_BAR
    quiet=$SHUI_COLOR_BAR_MUTED
  fi
  [[ "$kind" == title ]] && lead=$'\e[1m'

  _shui_fit "$left" $(( cols - 2 ))
  left="$REPLY"
  room=$(( cols - 2 - ${(m)#left} - 3 ))
  if [[ -n "$right" ]] && (( room > 0 )); then
    _shui_fit "$right" $room
    right="$REPLY"
  else
    right=""
  fi
  gap=$(( cols - 2 - ${(m)#left} - ${(m)#right} ))
  (( gap < 0 )) && gap=0

  local painted_left painted_right
  if [[ "$kind" == footer ]]; then
    _shui_screen_bar_hints "$left" "$bg" "$fg" "$quiet"; painted_left=$REPLY
  else
    painted_left="$bg$fg$lead$left$reset$bg$fg"
  fi
  _shui_screen_bar_steps "$right" "$bg" "$fg" "$quiet"; painted_right=$REPLY

  printf '\e[%d;1H\e[0m%s %s%s%*s%s%s %s' $row \
    "$bg$fg" "$painted_left" "$bg$fg" $gap "" "$painted_right" "$bg$fg" "$reset" \
    >&$_SHUI_SCREEN_FD
}

# _shui_screen_bar_hints <text> <bg> <bar> <barMuted> — key hints, two spaces
# apart, each "key words": the key in bar, the words in barMuted. Sets REPLY.
_shui_screen_bar_hints() {
  emulate -L zsh
  setopt extended_glob
  local text="$1" bg="$2" key="$3" word="$4" out="" hint
  local before
  local -a match mbegin mend
  while [[ -n "$text" ]]; do
    before=$text
    if [[ "$text" == (#b)([^ ]##)(*) ]]; then
      hint=$match[1] text=$match[2]
      out+="$bg$key$hint"
    fi
    if [[ "$text" == (#b)(( [^ ]##)##)(*) ]]; then
      out+="$bg$word$match[1]"
      text=$match[3]
    fi
    if [[ "$text" == (#b)(  ##)(*) ]]; then
      out+="$bg$word$match[1]"
      text=$match[2]
    fi
    [[ "$text" == "$before" ]] && { out+="$bg$word$text"; break; }
  done
  REPLY=$out
}

# _shui_screen_bar_steps <text> <bg> <bar> <barMuted> — a step indicator, steps
# " · " apart: the one holding ▸ in bar, the others in barMuted. Sets REPLY.
_shui_screen_bar_steps() {
  local text="$1" bg="$2" on="$3" off="$4" out="" step
  local -a steps=("${(@s: · :)text}")
  local -i i
  for (( i = 1; i <= ${#steps}; i++ )); do
    step=${steps[i]}
    (( i > 1 )) && out+="$bg$off · "
    if [[ "$step" == *▸* ]]; then out+="$bg$on$step"; else out+="$bg$off$step"; fi
  done
  REPLY=$out
}

# Clears from the cursor down. \e[J reaches past a scroll region to the last row,
# so with the screen up it would wipe the footer: there, each row from the cursor
# to the body's bottom is cleared instead (a cursor-down stops at the region's
# bottom margin).
_shui_erase_below() {
  if ! _shui_screen_active; then
    printf '\e[J'
    return
  fi
  local REPLY
  local -i i
  _shui_screen_body_rows
  printf '\e7\e[K'
  for (( i = 1; i < REPLY; i++ )); do printf '\e[B\e[2K'; done
  printf '\e8'
}
