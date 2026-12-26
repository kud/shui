#!/usr/bin/env zsh
#
# timeline — one rail from title to ending, for a command that runs top to bottom
# The contract (words, wrapping, asking, ctrl-c) is docs/timeline.mdx.
#
# shui is sourced, so every `shui timeline …` call runs in the caller's own shell
# and the timeline lives in the variables below: two commands cannot share one,
# and a crash leaves no state behind. The cost is that a call made in a subshell
# draws its lines but cannot tell the parent about them.

typeset -g  _SHUI_TIMELINE_OPEN=0
typeset -ga _SHUI_TIMELINE_PENDING=()
typeset -ga _SHUI_TIMELINE_PENDING_IDS=()
typeset -g  _SHUI_TIMELINE_STEP=""
typeset -g  _SHUI_TIMELINE_PID=""
typeset -g  _SHUI_TIMELINE_FILE=""
typeset -g  _SHUI_TIMELINE_LEVEL=0
typeset -g  _SHUI_TIMELINE_LIVE_WIDTH=0
typeset -g  _SHUI_TIMELINE_COLS=0
typeset -g  _SHUI_TIMELINE_ROWS=0
typeset -g  _SHUI_TIMELINE_LAST=""
typeset -g  _SHUI_TIMELINE_STTY=""
typeset -g  _SHUI_TIMELINE_ASK=""
typeset -g  _SHUI_TIMELINE_ASK_STTY=""
typeset -g  _SHUI_TIMELINE_HOOK=""
typeset -g  _SHUI_TIMELINE_OLD_TRAP=""
typeset -g  _SHUI_TIMELINE_OLD_FUNCTION=""
typeset -g  SHUI_TIMELINE_OUTPUT=""

# A colour or the start or end of a link: the two escapes wrapped text may hold.
typeset -g  _SHUI_TIMELINE_ESCAPE=$'\e(\\[[0-9;]#m|\\]8;[^\e]#\e\\\\)'

_shui_timeline() {
  # A quiet shui draws nothing, but a step is the caller's work and a question
  # nobody saw is not a yes, so SHUI_QUIET cannot simply return 0 here.
  if [[ -n "${SHUI_QUIET:-}" ]]; then
    _shui_timeline_quiet "$@"
    return
  fi

  local sub="${1:-}"
  (( $# )) && shift

  case "$sub" in
    start) _shui_timeline_start "$@"; return ;;
    step|skip|plan|note|raw|confirm|secret|end) ;;
    *)
      printf "shui timeline: unknown subcommand '%s'\nUsage: shui timeline start|step|skip|plan|note|raw|confirm|secret|end\n" "$sub" >&2
      return 1 ;;
  esac

  if (( ! _SHUI_TIMELINE_OPEN )); then
    printf 'shui timeline %s: no timeline is open; call shui timeline start first\n' "$sub" >&2
    return 1
  fi
  "_shui_timeline_$sub" "$@"
}

_shui_timeline_quiet() {
  case "${1:-}" in
    step)
      shift
      local terminal=0
      while (( $# )) && [[ "$1" != -- ]]; do
        [[ "$1" == --terminal ]] && terminal=1
        shift
      done
      (( $# > 1 )) || return 1
      shift
      if (( terminal )); then ( "$@" ); else ( "$@" ) >/dev/null 2>&1; fi ;;
    confirm|secret) return 2 ;;
  esac
}

# ── start, note, raw, end ────────────────────────────────────────────────────

_shui_timeline_start() {
  emulate -L zsh
  setopt no_local_traps

  # Loaded here, not when shui is sourced: zselect waits without the fork `sleep`
  # costs on every frame, sysopen creates a file exclusively without mktemp's.
  zmodload zsh/zselect zsh/system && zmodload -F zsh/files b:zf_rm || return 1

  local title="" hook="" arg
  local -i literal=0
  local steps=""
  for arg in "$@"; do
    (( literal )) && { title="$arg"; continue; }
    case "$arg" in
      --)               literal=1 ;;
      --steps=*)        steps="${arg#--steps=}" ;;
      --on-interrupt=*) hook="${arg#--on-interrupt=}" ;;
      --*)              printf "shui timeline start: unknown option '%s'\n" "$arg" >&2; return 1 ;;
      *)                title="$arg" ;;
    esac
  done
  if [[ -z "$title" ]]; then
    printf 'Usage: shui timeline start <title> [--steps="id:Label|…"] [--on-interrupt=<function>]\n' >&2
    return 1
  fi
  if [[ -n "$hook" ]] && (( ! $+functions[$hook] )); then
    printf "shui timeline start: no function named '%s'\n" "$hook" >&2
    return 1
  fi

  (( _SHUI_TIMELINE_OPEN )) || _shui_timeline_save_trap
  _SHUI_TIMELINE_OPEN=1
  _shui_timeline_set_pending "$steps"
  _SHUI_TIMELINE_STEP=""
  _SHUI_TIMELINE_PID=""
  _SHUI_TIMELINE_HOOK="$hook"
  SHUI_TIMELINE_OUTPUT=""
  _SHUI_TIMELINE_LEVEL=$ZSH_SUBSHELL
  TRAPINT() { _shui_timeline_interrupt; return 130 }

  local -A glyph
  local -a reply
  local REPLY line edge
  _shui_timeline_glyphs
  _shui_timeline_cols
  _shui_timeline_clean "$title"
  _shui_timeline_wrap $(( _SHUI_TIMELINE_COLS - 3 )) "$REPLY"
  edge="${glyph[top]}"
  for line in "${reply[@]}"; do
    print -r -- "${glyph[muted]}${edge}${glyph[reset]}  ${glyph[bold]}${line}${glyph[reset]}"
    edge="${glyph[rail]}"
  done
  _SHUI_TIMELINE_LAST=title
}

_shui_timeline_note() {
  emulate -L zsh
  setopt extended_glob

  local -A glyph
  local -a reply lines
  _shui_positional "$@"
  lines=("${(@f)${reply[*]}}")
  local REPLY line indent
  while (( $#lines )) && [[ -z "${lines[1]//[[:space:]]/}" ]]; do lines[1]=(); done
  while (( $#lines )) && [[ -z "${lines[-1]//[[:space:]]/}" ]]; do lines[-1]=(); done
  (( $#lines )) || return 0

  _shui_timeline_glyphs
  _shui_timeline_cols
  # Under the steps' text, unless that would leave fewer than 40 columns.
  local -i left=14
  (( _SHUI_TIMELINE_COLS && _SHUI_TIMELINE_COLS < 54 )) && left=3

  _shui_timeline_gap
  for line in "${lines[@]}"; do
    _shui_timeline_clean "$line"
    line="$REPLY"
    if [[ -z "${line// /}" ]]; then
      _shui_timeline_rail
      continue
    fi
    # What stays to the left of every continuation line: the spaces the line
    # starts with, and its bullet.
    indent="${(M)line## #}"
    [[ "${line[${#indent}+1,-1]}" == [-*]' '* ]] && indent+="${line[${#indent}+1,${#indent}+2]}"
    _shui_timeline_wrap $(( _SHUI_TIMELINE_COLS - left - ${#indent} )) "${line[${#indent}+1,-1]}"
    _shui_timeline_rail "${(l:left-1:)}${indent}${reply[1]}"
    for line in "${(@)reply[2,-1]}"; do
      _shui_timeline_rail "${(l:left-1+${#indent}:)}${line}"
    done
  done
  _SHUI_TIMELINE_LAST=note
}

# Another program's output, untouched and off the rail. The caller could print it
# itself, but then nothing would know to leave an empty rail line before it.
_shui_timeline_raw() {
  emulate -L zsh
  setopt extended_glob
  local -A glyph
  local -a reply
  _shui_positional "$@"
  local text="${${reply[*]}%%$'\n'#}"
  [[ -n "$text" ]] || return 0
  _shui_timeline_glyphs
  _shui_timeline_gap
  print -r -- "$text"
  _SHUI_TIMELINE_LAST=raw
}

_shui_timeline_end() {
  emulate -L zsh
  setopt no_local_traps

  local -a reply
  _shui_positional "$@"; set -- "${reply[@]}"
  local state="${1:-}"
  if [[ "$state" != (done|stopped|skipped) || -z "${2:-}" ]]; then
    printf 'Usage: shui timeline end done|stopped|skipped <what changed>\n' >&2
    return 1
  fi

  local -A glyph
  local -a reply
  local step
  _shui_timeline_glyphs
  _shui_timeline_cols
  for step in "${_SHUI_TIMELINE_PENDING[@]}"; do
    _shui_timeline_entry skipped "$step"
  done
  _shui_timeline_gap
  _shui_timeline_ending "$state" "$2"

  _SHUI_TIMELINE_OPEN=0
  _SHUI_TIMELINE_PENDING=() _SHUI_TIMELINE_PENDING_IDS=()
  _shui_timeline_restore_trap
}

# What is still to come, replaced whole: for a plan that changes mid-run. An
# empty plan clears it.
_shui_timeline_plan() {
  local -a reply
  _shui_positional "$@"
  _shui_timeline_set_pending "${(j:|:)reply}"
}

# "id:Label|…" into the pending labels and their ids. The id is what a step's
# --id matches, so the finished line can say something else than the plan did.
# A bare label, or one whose part before the colon is not a single word, is its
# own id.
_shui_timeline_set_pending() {
  emulate -L zsh
  setopt extended_glob
  local entry
  local -a match mbegin mend
  _SHUI_TIMELINE_PENDING=() _SHUI_TIMELINE_PENDING_IDS=()
  for entry in "${(@s:|:)1}"; do
    [[ -n "$entry" ]] || continue
    if [[ "$entry" == (#b)([[:alnum:]_.-]##):(?*) ]]; then
      _SHUI_TIMELINE_PENDING_IDS+=("$match[1]")
      _SHUI_TIMELINE_PENDING+=("$match[2]")
    else
      _SHUI_TIMELINE_PENDING_IDS+=("$entry")
      _SHUI_TIMELINE_PENDING+=("$entry")
    fi
  done
}

# Takes the first pending entry with this id, or with this label when no id is
# given, off the plan.
_shui_timeline_consume() {
  local -i at
  if [[ -n "$1" ]]; then
    at=${_SHUI_TIMELINE_PENDING_IDS[(ie)$1]}
  else
    at=${_SHUI_TIMELINE_PENDING[(ie)$2]}
  fi
  (( at <= ${#_SHUI_TIMELINE_PENDING} )) || return 0
  _SHUI_TIMELINE_PENDING[$at]=()
  _SHUI_TIMELINE_PENDING_IDS[$at]=()
}

# A step marked not run mid-run, while the timeline keeps going. Consumes any
# matching announced step from the pending plan; consecutive skipped entries
# pack without a blank rail line.
_shui_timeline_skip() {
  emulate -L zsh

  local label="" id="" reason="" arg REPLY
  local -i literal=0
  for arg in "$@"; do
    (( literal )) && { label="$arg"; continue; }
    case "$arg" in
      --)          literal=1 ;;
      --id=*)      id="${arg#--id=}" ;;
      --reason=*)  reason="${arg#--reason=}" ;;
      --*)         printf "shui timeline skip: unknown option '%s'\n" "$arg" >&2; return 1 ;;
      *)           label="$arg" ;;
    esac
  done
  if [[ -z "$label" ]]; then
    printf 'Usage: shui timeline skip [--id=<id>] [--reason=<reason>] <label>\n' >&2
    return 1
  fi

  local -A glyph
  local -a reply
  _shui_timeline_glyphs
  _shui_timeline_cols
  _shui_timeline_consume "$id" "$label"
  if [[ -n "$reason" ]]; then
    _shui_timeline_entry skipped "$label ${glyph[dot]} $reason"
  else
    _shui_timeline_entry skipped "$label"
  fi
}


# ── step ─────────────────────────────────────────────────────────────────────

# Not under `emulate`: the step's command may be a function of the caller's, and
# it must run with the caller's own options.
_shui_timeline_step() {
  setopt local_options no_monitor no_notify no_bg_nice

  local label="" id="" arg
  local -i detail=0 terminal=0 code=0
  while (( $# )) && [[ "$1" != -- ]]; do
    arg="$1"; shift
    case "$arg" in
      --detail)   detail=1 ;;
      --id=*)     id="${arg#--id=}" ;;
      --terminal) terminal=1 ;;
      --*)        printf "shui timeline step: unknown option '%s'\n" "$arg" >&2; return 1 ;;
      *)          label="$arg" ;;
    esac
  done
  (( $# )) && shift
  if [[ -z "$label" ]] || (( ! $# )); then
    printf 'Usage: shui timeline step <label> [--id=<id>] [--detail | --terminal] -- <command> [args…]\n' >&2
    return 1
  fi
  if (( detail && terminal )); then
    printf 'shui timeline step: --terminal captures nothing, so it cannot be used with --detail\n' >&2
    return 1
  fi

  SHUI_TIMELINE_OUTPUT=""

  # Every step runs in a subshell, so whether it can change the caller's variables
  # never depends on a flag or a terminal. It drops the inherited trap: one that
  # lands just before a `read` would be noted and then wait for the read to end.
  if (( terminal )); then
    _shui_timeline_started "$label" "$id"
    _SHUI_TIMELINE_LAST=program
    _SHUI_TIMELINE_STTY=$(stty -g 2>/dev/null </dev/tty) 2>/dev/null || _SHUI_TIMELINE_STTY=""
    ( trap - INT; "$@" ) || code=$?
    _shui_timeline_take_back
  else
    local out
    if ! _shui_timeline_capture; then
      printf 'shui timeline step: cannot write to %s\n' "${TMPDIR:-/tmp}" >&2
      return 1
    fi
    _shui_timeline_started "$label" "$id"
    # A background job gets no keyboard, but keeps a stdin the caller piped in.
    if [[ -t 0 ]]; then
      ( trap - INT; "$@" ) </dev/null >&$out 2>&1 &
    else
      ( trap - INT; "$@" ) <&0 >&$out 2>&1 &
    fi
    _SHUI_TIMELINE_PID=$!
    exec {out}>&-
    _SHUI_TIMELINE_COLS=0
    if [[ -t 1 ]]; then _shui_timeline_live "$label"; fi
    wait $_SHUI_TIMELINE_PID || code=$?
    _SHUI_TIMELINE_PID=""
    _shui_timeline_read_capture
  fi

  _SHUI_TIMELINE_STEP=""
  _shui_timeline_finished "$label" $code $detail
  return $code
}

# The gap is drawn before the step runs, so that its spinner turns where the
# finished line will be.
_shui_timeline_started() {
  emulate -L zsh
  local -A glyph
  _shui_timeline_glyphs
  _shui_timeline_gap
  _SHUI_TIMELINE_STEP="$1"
  _shui_timeline_consume "${2:-}" "$1"
}

_shui_timeline_finished() {
  emulate -L zsh
  setopt extended_glob
  local label="$1" REPLY line
  local -i code=$2 detail=$3
  local -a lines=() reply
  local -A glyph
  _shui_timeline_glyphs

  if (( code || detail )); then
    for line in "${(@f)SHUI_TIMELINE_OUTPUT}"; do
      _shui_timeline_foreign "$line"
      lines+=("$REPLY")
    done
    while (( $#lines )) && [[ -z "${lines[-1]// /}" ]]; do lines[-1]=(); done
    while (( $#lines )) && [[ -z "${lines[1]// /}" ]]; do lines[1]=(); done
  fi

  # A failure is shown whole. With --detail, one line of it is the reason itself.
  if (( code && ! ( detail && $#lines == 1 ) )); then
    _shui_timeline_entry stopped "$label ${glyph[dot]} exit $code" "${lines[@]}"
  elif (( code )); then
    _shui_timeline_entry stopped "$label ${glyph[dot]} ${lines[1]## #}"
  elif (( $#lines )); then
    _shui_timeline_entry done "$label ${glyph[dot]} ${lines[-1]## #}"
  else
    _shui_timeline_entry done "$label"
  fi
}

# A private file to catch output in; the caller's $out writes to it.
_shui_timeline_capture() {
  _SHUI_TIMELINE_FILE="${TMPDIR:-/tmp}/shui-timeline-$$-$RANDOM$RANDOM"
  sysopen -w -m 600 -o creat,excl,cloexec -u out "$_SHUI_TIMELINE_FILE" 2>/dev/null
}

# Opened by name, and only now. A descriptor held since before the command ran
# would let the file be unlinked sooner, but at the end of a pipeline `wait` makes
# zsh close a number it had already freed, and that can be the one held.
_shui_timeline_read_capture() {
  emulate -L zsh
  local chunk in
  SHUI_TIMELINE_OUTPUT=""
  sysopen -r -o cloexec -u in "$_SHUI_TIMELINE_FILE" || return 0
  while sysread -i $in chunk; do SHUI_TIMELINE_OUTPUT+="$chunk"; done
  exec {in}<&-
  _shui_timeline_drop_capture
}

_shui_timeline_drop_capture() {
  [[ -n "$_SHUI_TIMELINE_FILE" ]] && zf_rm -f "$_SHUI_TIMELINE_FILE"
  _SHUI_TIMELINE_FILE=""
}

# The live line, redrawn until the command is over. The cursor stays visible: a
# cursor never hidden is one no crash can leave hidden.
_shui_timeline_live() {
  emulate -L zsh
  local REPLY text
  local -a frames=(⠋ ⠙ ⠹ ⠸ ⠼ ⠴ ⠦ ⠧ ⠇ ⠏)
  local -A glyph
  local -i frame=0 tick=0 was=0
  _shui_timeline_glyphs
  (( glyph[ascii] )) && frames=('-' '\' '|' '/')
  _shui_timeline_foreign "$1"
  text="$REPLY"

  # The window is measured on every frame: zsh holds back SIGWINCH except while it
  # waits for a foreground command, so a trap would hear of a resize too late.
  while kill -0 $_SHUI_TIMELINE_PID 2>/dev/null; do
    if (( tick % 10 == 0 )); then
      was=$_SHUI_TIMELINE_COLS
      _shui_timeline_cols
      if (( frame && was == _SHUI_TIMELINE_COLS )); then
        # Same width: only the spinner moves, so the tail under it stays still.
        printf "\r%s%s%s\e[%dC" "${glyph[primary]}" "${frames[frame % $#frames + 1]}" \
          "${glyph[reset]}" $(( _SHUI_TIMELINE_LIVE_WIDTH - 1 ))
      else
        _shui_timeline_clear_live
        _shui_fit "$text" $(( _SHUI_TIMELINE_COLS - 15 ))
        printf "%s%s  running%s    %s" "${glyph[primary]}" "${frames[frame % $#frames + 1]}" \
          "${glyph[reset]}" "$REPLY"
        _SHUI_TIMELINE_LIVE_WIDTH=$(( 14 + ${(m)#REPLY} ))
        _shui_timeline_tail $_SHUI_TIMELINE_LIVE_WIDTH
      fi
      (( frame++ ))
    fi
    (( tick++ ))
    zselect -t 1
  done
  # A command can be over before the first frame.
  (( _SHUI_TIMELINE_COLS )) || _shui_timeline_cols
  _shui_timeline_clear_live
}

# Back to the start of the live line and clear it, wherever a narrower window has
# folded it since it was drawn. Reads the width _shui_timeline_cols last measured.
_shui_timeline_clear_live() {
  emulate -L zsh
  local REPLY
  _shui_rows_drawn $_SHUI_TIMELINE_COLS $_SHUI_TIMELINE_LIVE_WIDTH
  (( REPLY > 1 )) && printf '\e[%dA' $(( REPLY - 1 ))
  printf '\r'; _shui_erase_below
  _SHUI_TIMELINE_LIVE_WIDTH=0
}

# _shui_timeline_tail <column> [<id to leave out>]
# What is still to come, under the live line: one empty rail line, then at most
# five rows, each cut to one, with no gap between them. Printed from the live
# line, which it leaves the cursor on, at <column>. Clearing the live line clears
# the tail with it. Nothing in a pipe, or in a window under 12 rows.
_shui_timeline_tail() {
  emulate -L zsh
  local -i col=$1 i
  local skip="${2:-}" out label REPLY
  local -a labels=()
  (( _SHUI_TIMELINE_COLS && _SHUI_TIMELINE_ROWS >= 12 )) || return 0
  for (( i = 1; i <= ${#_SHUI_TIMELINE_PENDING}; i++ )); do
    [[ -n "$skip" && "${_SHUI_TIMELINE_PENDING_IDS[i]}" == "$skip" ]] && continue
    labels+=("${_SHUI_TIMELINE_PENDING[i]}")
  done
  (( $#labels )) || return 0
  (( $#labels > 5 )) && labels=("${(@)labels[1,4]}" "and $(( $#labels - 4 )) more")

  out=$'\n'"${glyph[muted]}${glyph[rail]}${glyph[reset]}"
  for label in "${labels[@]}"; do
    _shui_timeline_foreign "$label"
    _shui_fit "$REPLY" $(( _SHUI_TIMELINE_COLS - 15 ))
    out+=$'\n'"${glyph[muted]}${glyph[pending]}${(l:13:)}${REPLY}${glyph[reset]}"
  done
  out+=$'\e['$(( $#labels + 1 ))$'A\r'
  (( col > 0 )) && out+=$'\e['$col'C'
  printf '%s' "$out"
}

# ── confirm ──────────────────────────────────────────────────────────────────

# 0 yes, 1 no, 2 nobody to ask.
_shui_timeline_confirm() {
  emulate -L zsh

  local question="" default=n arg
  local -i literal=0
  for arg in "$@"; do
    (( literal )) && { question="$arg"; continue; }
    case "$arg" in
      --)              literal=1 ;;
      --default=[yY]*) default=y ;;
      --default=*)     default=n ;;
      --*)             printf "shui timeline confirm: unknown option '%s'\n" "$arg" >&2; return 1 ;;
      *)               question="$arg" ;;
    esac
  done
  if [[ -z "$question" ]]; then
    printf 'Usage: shui timeline confirm [--default=y|n] <question>\n' >&2
    return 1
  fi

  [[ -t 1 ]] || return 2

  local -A glyph
  local -a reply
  local REPLY old_stty hint="(y/N)" answer=""
  [[ $default == y ]] && hint="(Y/n)"
  _shui_timeline_glyphs
  _shui_timeline_cols

  # -isig makes ctrl-c a keypress, so the terminal is put back before anything
  # else happens. Without that certainty there is no safe way to ask, and the line
  # says so: an error must not read as the person's own no.
  if ! { old_stty=$(stty -g </dev/tty) &&
    stty -echo -icanon -isig min 1 time 0 </dev/tty >/dev/null } 2>/dev/null; then
    _shui_timeline_entry unanswered "$question could not ask"
    return 2
  fi

  # Whatever was typed before the question was on screen does not answer it.
  while IFS= read -rk1 -t 0 arg </dev/tty; do :; done

  _shui_timeline_entry asking "$question $hint"
  local -a widths=()
  for arg in "${reply[@]}"; do
    _shui_timeline_width "$arg"
    widths+=($(( 14 + REPLY )))
  done
  # Back up beside the hint, where the answer will be.
  local -i col=$(( widths[-1] + 1 ))
  (( col >= _SHUI_TIMELINE_COLS )) && col=$(( _SHUI_TIMELINE_COLS - 1 ))
  printf "\e[A\r\e[%dC" $col
  _shui_timeline_tail $col

  while [[ -z "$answer" ]]; do
    if ! _shui_read_key; then answer="could not ask"; break; fi
    case "$REPLY" in
      y|Y)     answer=yes ;;
      n|N)     answer=no ;;
      enter)   [[ $default == y ]] && answer=yes || answer=no ;;
      $'\x03') answer=interrupted ;;
      $'\x04') answer=no ;;
    esac
  done
  stty "$old_stty" </dev/tty >/dev/null 2>&1

  # The window may have folded the question further since it was drawn.
  _shui_timeline_cols
  _shui_rows_drawn $_SHUI_TIMELINE_COLS $widths
  (( REPLY > 1 )) && printf '\e[%dA' $(( REPLY - 1 ))
  printf '\r'; _shui_erase_below
  _SHUI_TIMELINE_LAST=gap
  case "$answer" in
    yes|no) _shui_timeline_entry answered "$question ${glyph[bold]}$answer${glyph[reset]}" ;;
    *)      _shui_timeline_entry unanswered "$question $answer" ;;
  esac

  case "$answer" in
    yes)         return 0 ;;
    no)          return 1 ;;
    interrupted) kill -INT $sysparams[pid]; return 130 ;;
    *)           return 2 ;;
  esac
}

# ── secret ───────────────────────────────────────────────────────────────────

# One hidden line, asked on the rail. 0 with the line in REPLY, 1 when the input
# was closed, 2 when there is nobody to ask, 130 for ctrl-c. The question is
# cleared once answered, so what the caller draws next takes its place: a step,
# or a note and the same question again.
#
# Read the way the password component reads: canonical, echo off, ctrl-c left a signal, the shape
# a terminal watches for before it turns on secure keyboard entry. Ctrl-C reaches
# the timeline's own trap, and _shui_timeline_stop_step puts the terminal back.
_shui_timeline_secret() {
  emulate -L zsh

  local label="" id="" arg
  local -i literal=0
  for arg in "$@"; do
    (( literal )) && { label="$arg"; continue; }
    case "$arg" in
      --)      literal=1 ;;
      --id=*)  id="${arg#--id=}" ;;
      --*)     printf "shui timeline secret: unknown option '%s'\n" "$arg" >&2; return 1 ;;
      *)       label="$arg" ;;
    esac
  done
  if [[ -z "$label" ]]; then
    printf 'Usage: shui timeline secret [--id=<id>] <label>\n' >&2
    return 1
  fi

  [[ -t 1 ]] || return 2

  local -A glyph
  local -a reply
  local old_stty value="" text
  local -i closed=0
  _shui_timeline_glyphs
  _shui_timeline_cols

  if ! { old_stty=$(stty -g </dev/tty) &&
    stty -echo icanon isig </dev/tty >/dev/null } 2>/dev/null; then
    _shui_timeline_entry unanswered "$label could not ask"
    return 2
  fi

  _shui_timeline_gap
  _shui_timeline_foreign "$label"
  # One cell is kept free after the label, where the cursor waits.
  _shui_fit "$REPLY" $(( _SHUI_TIMELINE_COLS - 16 ))
  text="$REPLY"
  printf '%s%s  your turn%s  %s ' "${glyph[primary]}" "${glyph[asking]}" "${glyph[reset]}" "$text"
  _SHUI_TIMELINE_LIVE_WIDTH=$(( 15 + ${(m)#text} ))
  _shui_timeline_tail $_SHUI_TIMELINE_LIVE_WIDTH "$id"

  _SHUI_TIMELINE_ASK="$label" _SHUI_TIMELINE_ASK_STTY="$old_stty"
  IFS= read -r value </dev/tty || closed=1
  # Ctrl-C at a prompt: the trap has already closed the rail.
  [[ -n "$_SHUI_TIMELINE_ASK" ]] || return 130
  stty "$old_stty" </dev/tty >/dev/null 2>&1
  _SHUI_TIMELINE_ASK="" _SHUI_TIMELINE_ASK_STTY=""

  _shui_timeline_cols
  _shui_timeline_clear_live
  _SHUI_TIMELINE_LAST=gap
  if (( closed )); then
    _shui_timeline_entry unanswered "$label no input"
    return 1
  fi
  REPLY="$value"
}

# ── ctrl-c ───────────────────────────────────────────────────────────────────

# Not under `emulate`, so that the caller's function runs with the caller's options.
_shui_timeline_interrupt() {
  # The kernel holds SIGINT back while its trap runs, and everything started here
  # inherits that. With traps_async zsh lets it through whenever it waits for a
  # command, so a second ctrl-c quits at once, whatever the caller's function is at.
  setopt local_options traps_async

  # Subshells inherit the trap; only the shell that opened the timeline closes it.
  (( ZSH_SUBSHELL == _SHUI_TIMELINE_LEVEL )) || exit 130

  _shui_timeline_stop_step
  if [[ -n "$_SHUI_TIMELINE_HOOK" ]]; then "$_SHUI_TIMELINE_HOOK"; fi
  if (( _SHUI_TIMELINE_OPEN )); then _shui_timeline_end stopped "Interrupted."; fi

  # The handler the caller had before `start` is back in place: let it decide.
  if (( $+functions[TRAPINT] )); then
    TRAPINT 2
  elif [[ -n "$_SHUI_TIMELINE_OLD_TRAP" ]]; then
    eval "$_SHUI_TIMELINE_OLD_TRAP"
  fi

  # At a prompt, exit would close the terminal; returning 130 from the trap stops
  # the running command instead.
  [[ -o interactive ]] || exit 130
}

# Stops the running step and everything under it, and draws it as interrupted.
_shui_timeline_stop_step() {
  emulate -L zsh
  setopt no_local_traps traps_async
  trap - INT

  local pid
  local -a tree=() reply
  local -A glyph
  if [[ -n "$_SHUI_TIMELINE_PID" ]]; then
    _shui_timeline_tree $_SHUI_TIMELINE_PID
    kill -TERM $tree 2>/dev/null
  fi
  _shui_timeline_drop_capture

  _shui_timeline_glyphs
  if [[ -t 1 ]]; then
    _shui_timeline_cols
    [[ "$_SHUI_TIMELINE_LAST" == program ]] || _shui_timeline_clear_live
  fi
  [[ "$_SHUI_TIMELINE_LAST" == program ]] && _shui_timeline_take_back
  if [[ -n "$_SHUI_TIMELINE_STEP" ]]; then
    _shui_timeline_entry stopped "$_SHUI_TIMELINE_STEP ${glyph[dot]} interrupted"
    _SHUI_TIMELINE_STEP=""
  fi
  if [[ -n "$_SHUI_TIMELINE_ASK" ]]; then
    [[ -n "$_SHUI_TIMELINE_ASK_STTY" ]] && stty "$_SHUI_TIMELINE_ASK_STTY" </dev/tty 2>/dev/null
    _shui_timeline_entry unanswered "$_SHUI_TIMELINE_ASK interrupted"
    _SHUI_TIMELINE_ASK="" _SHUI_TIMELINE_ASK_STTY=""
  fi

  # What ignores TERM gets a second to leave by itself. The wait is a `sleep`, not
  # zselect, because a second ctrl-c can only end a wait for a command.
  local -i waited=0
  while (( waited++ < 20 )); do
    for pid in $tree; do kill -0 $pid 2>/dev/null || tree=(${tree:#$pid}); done
    (( $#tree )) || break
    sleep 0.05
  done
  (( $#tree )) && kill -KILL $tree 2>/dev/null
  _SHUI_TIMELINE_PID=""
}

# A process and all its descendants, in the caller's `tree`. The step's command is
# not a process group of its own: that would stop it the moment it touched the
# terminal.
_shui_timeline_tree() {
  emulate -L zsh
  local -A children
  local -a queue=($1)
  local pid parent
  while read -r pid parent; do children[$parent]+=" $pid"; done < <(ps -axo pid=,ppid=)
  while (( $#queue )); do
    tree+=($queue[1])
    queue+=(${=children[$queue[1]]:-})
    shift queue
  done
}

_shui_timeline_save_trap() {
  _SHUI_TIMELINE_OLD_TRAP=""
  _SHUI_TIMELINE_OLD_FUNCTION="${functions[TRAPINT]:-}"
  [[ -n "$_SHUI_TIMELINE_OLD_FUNCTION" ]] && return 0

  # `trap` prints nothing inside $(…), so its list goes through a file.
  local out SHUI_TIMELINE_OUTPUT=""
  _shui_timeline_capture || return 0
  trap >&$out
  exec {out}>&-
  _shui_timeline_read_capture
  local -a words=(${(z)SHUI_TIMELINE_OUTPUT})
  local -i i
  for (( i = 1; i <= $#words - 3; i++ )); do
    [[ "${words[i]}" == trap && "${words[i+1]}" == -- && "${words[i+3]}" == INT ]] &&
      _SHUI_TIMELINE_OLD_TRAP="${(Q)words[i+2]}"
  done
  return 0
}

_shui_timeline_restore_trap() {
  trap - INT
  if [[ -n "$_SHUI_TIMELINE_OLD_FUNCTION" ]]; then
    functions[TRAPINT]="$_SHUI_TIMELINE_OLD_FUNCTION"
  elif [[ -n "$_SHUI_TIMELINE_OLD_TRAP" ]]; then
    trap "$_SHUI_TIMELINE_OLD_TRAP" INT
  fi
}

# ── drawing ──────────────────────────────────────────────────────────────────

# Fills the caller's `glyph`: the characters, and colours that are empty when this
# call's stdout is not a terminal, whatever it was when shui was sourced. The icon
# set only decides between Unicode and ASCII: a Nerd Font icon is often drawn wider
# than one cell, and the rail would jog around it.
_shui_timeline_glyphs() {
  emulate -L zsh
  glyph=(
    ascii 0  top ┌  rail │  dot ·
    done ✓  stopped ✗  skipped -  asking ◆  answered ◇  unanswered -  pending ○
  )
  if [[ "${_SHUI_ICONS:-}" == ascii ]] || ! eval ": \$'\\U2713'" 2>/dev/null; then
    glyph=(
      ascii 1  top /  rail '|'  dot -
      done +  stopped x  skipped -  asking '*'  answered o  unanswered -  pending .
    )
  fi
  glyph+=(color 0 muted '' bold '' primary '' success '' error '' reset '')
  if (( _SHUI_COLOR_DEPTH )) && [[ -t 1 || -n "${FORCE_COLOR:-}" ]]; then
    glyph+=(
      color 1 muted "$SHUI_COLOR_MUTED" bold "$SHUI_BOLD" primary "$SHUI_COLOR_ACCENT"
      success "$SHUI_COLOR_SUCCESS" error "$SHUI_COLOR_ERROR" reset "$SHUI_RESET"
    )
  fi
}

# Columns to draw in, 0 for a pipe, which is never wrapped. Sets a global rather
# than printing: inside $(…) stdout is the capture pipe, never the terminal.
_shui_timeline_cols() {
  local -a reply
  _SHUI_TIMELINE_COLS=0 _SHUI_TIMELINE_ROWS=0
  [[ -t 1 ]] || return 0
  _shui_tty_size
  _SHUI_TIMELINE_ROWS=$reply[1]
  _SHUI_TIMELINE_COLS=$(( reply[2] < 24 ? 24 : reply[2] ))
}

_shui_timeline_rail() {
  print -r -- "${glyph[muted]}${glyph[rail]}${glyph[reset]}${1:-}"
}

# The empty rail line between two entries, unless one has just been drawn.
_shui_timeline_gap() {
  [[ "$_SHUI_TIMELINE_LAST" == gap ]] && return 0
  _shui_timeline_rail
  _SHUI_TIMELINE_LAST=gap
}

# The terminal, back from a program that had it. Killed at a passphrase it leaves
# echo off, and the cursor may be anywhere on its line: a row of spaces folds onto
# the next line from any column but the first, where it changes nothing.
_shui_timeline_take_back() {
  [[ -n "$_SHUI_TIMELINE_STTY" ]] && stty "$_SHUI_TIMELINE_STTY" </dev/tty 2>/dev/null
  _SHUI_TIMELINE_STTY=""
  _shui_timeline_cols
  (( _SHUI_TIMELINE_COLS )) && printf '%*s\r\e[K' $_SHUI_TIMELINE_COLS ''
  return 0
}

# Sets the caller's `word` and `color` for a state.
_shui_timeline_state() {
  case "$1" in
    done)       word=done        color="${glyph[success]}" ;;
    stopped)    word=stopped     color="${glyph[bold]}${glyph[error]}" ;;
    skipped)    word="not run"   color="${glyph[muted]}" ;;
    asking)     word="your turn" color="${glyph[primary]}" ;;
    answered)   word=answered    color="${glyph[primary]}" ;;
    unanswered) word="no answer" color="${glyph[muted]}" ;;
  esac
}

# _shui_timeline_entry <state> <text> [<reason line>…]
# The glyph on the rail, the word padded to 11 cells, then the text under itself,
# in the width _shui_timeline_cols last measured: asking costs a process, so
# callers do it once per call or per frame. Leaves the wrapped lines in the
# caller's `reply`.
_shui_timeline_entry() {
  emulate -L zsh
  local state="$1" text="$2" word color REPLY line
  local -i width=$(( _SHUI_TIMELINE_COLS ? _SHUI_TIMELINE_COLS - 14 : 0 ))
  local -a lines=()
  shift 2
  _shui_timeline_state "$state"
  [[ "$state" == skipped ]] && text="${glyph[muted]}$text${glyph[reset]}"

  _shui_timeline_clean "$text"
  _shui_timeline_wrap $width "$REPLY"
  lines=("${reply[@]}")
  for line in "$@"; do
    _shui_timeline_wrap $width "$line"
    lines+=("${reply[@]}")
  done

  [[ "$state" == skipped && "$_SHUI_TIMELINE_LAST" == skipped ]] || _shui_timeline_gap
  print -r -- "${color}${glyph[$state]}  ${(r:11:)word}${glyph[reset]}${lines[1]}"
  for line in "${(@)lines[2,-1]}"; do
    _shui_timeline_rail "${line:+${(l:13:)}$line}"
  done
  reply=("${lines[@]}")
  _SHUI_TIMELINE_LAST="$state"
}

# The last glyph on the rail: a step in bold, with no rail under it. Bold because it
# is the line to read, so even `not run` keeps its text undimmed.
_shui_timeline_ending() {
  emulate -L zsh
  local word color REPLY line
  _shui_timeline_state "$1"
  _shui_timeline_clean "${glyph[bold]}$2${glyph[reset]}"
  _shui_timeline_wrap $(( _SHUI_TIMELINE_COLS - 14 )) "$REPLY"
  print -r -- "${color}${glyph[$1]}  ${(r:11:)word}${glyph[reset]}${reply[1]}"
  for line in "${(@)reply[2,-1]}"; do print -r -- "${(l:14:)}$line"; done
}

# ── text ─────────────────────────────────────────────────────────────────────

# Another program's line as plain text: what a carriage return left visible, no
# escapes, no control characters. Sets REPLY.
_shui_timeline_foreign() {
  emulate -L zsh
  setopt extended_glob
  local s="${1%%$'\r'#}"
  s="${s##*$'\r'}"
  s="${s//$'\e'\][^$'\a\e']#($'\a'|$'\e\\')/}"
  _shui_plain "$s"
}

# The caller's own text: colours and links survive when this call has colour,
# everything else a terminal would act on is dropped. Sets REPLY.
_shui_timeline_clean() {
  emulate -L zsh
  setopt extended_glob
  local -a match mbegin mend
  if (( ! glyph[color] )); then
    _shui_timeline_foreign "${1//$'\n'/ }"
    return
  fi
  local s="${1//(#b)($'\e]8;'[^$'\a\e']#)$'\a'/$match[1]$'\e\\'}"
  s="${s//$'\e'\[[0-9;?]#[@-ln-~]/}"
  REPLY="${s//[$'\x01'-$'\x1a'$'\x1c'-$'\x1f'$'\x7f']/ }"
}

# Columns a cleaned text takes. Sets REPLY.
_shui_timeline_width() {
  emulate -L zsh
  setopt extended_glob
  local s="${1//$'\e'(\[[0-9;]#m|\]8;[^$'\e']#$'\e\\')/}"
  REPLY=${(m)#s}
}

# _shui_timeline_wrap <width> <text> — greedy on spaces, a word longer than a
# whole line is cut; a width of 0 or less never wraps. Sets reply.
_shui_timeline_wrap() {
  emulate -L zsh
  setopt extended_glob
  local -i width=$1 used=0 gap=0 size
  local text="$2" line="" word rest char REPLY
  local -a match mbegin mend
  reply=("$text")
  (( width > 0 )) || return 0
  _shui_timeline_width "$text"
  (( REPLY <= width )) && return 0

  reply=()
  while [[ -n "$text" ]]; do
    word="${(M)text## #}"
    gap=${#word}
    text="${text[gap+1,-1]}"
    word="${text%% *}"
    text="${text[${#word}+1,-1]}"
    [[ -n "$word" ]] || break
    _shui_timeline_width "$word"
    size=$REPLY
    if (( used && used + gap + size > width )); then
      reply+=("$line")
      line="" used=0 gap=0
    fi
    line+="${(l:gap:)}"
    (( used += gap ))
    if (( used + size <= width )); then
      line+="$word"
      (( used += size ))
      continue
    fi
    rest="$word"
    while [[ -n "$rest" ]]; do
      if [[ "$rest" == (#b)(${~_SHUI_TIMELINE_ESCAPE})* ]]; then
        line+="$match[1]"
        rest="${rest[${#match[1]}+1,-1]}"
        continue
      fi
      char="${rest[1]}"
      rest="${rest[2,-1]}"
      if (( used && used + ${(m)#char} > width )); then
        reply+=("$line")
        line="" used=0
      fi
      line+="$char"
      (( used += ${(m)#char} ))
    done
  done
  reply+=("$line")
  _shui_timeline_contain
}

# Closes each line's colour and link before the break and reopens them after it,
# so neither reaches the rail. Works on the caller's `reply`.
_shui_timeline_contain() {
  emulate -L zsh
  setopt extended_glob
  local color="" link="" rest before after code
  local -i i
  local -a match mbegin mend
  [[ "${(j::)reply}" == *$'\e'* ]] || return 0
  for (( i = 1; i <= $#reply; i++ )); do
    before="${link}${color}"
    rest="${reply[i]}"
    while [[ "$rest" == (#b)[^$'\e']#(${~_SHUI_TIMELINE_ESCAPE})(*) ]]; do
      code="$match[1]" rest="$match[-1]"
      case "$code" in
        $'\e[m'|$'\e[0m') color="" ;;
        $'\e]8;;\e\\')    link="" ;;
        $'\e]8;'*)        link="$code" ;;
        *)                color+="$code" ;;
      esac
    done
    after=""
    [[ -n "$color" ]] && after+=$'\e[0m'
    [[ -n "$link" ]] && after+=$'\e]8;;\e\\'
    reply[i]="${before}${reply[i]}${after}"
  done
}
