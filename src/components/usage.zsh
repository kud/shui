#!/usr/bin/env zsh

# Command help, in one shape: what the command is, the two ways to run it, then
# its commands, options and examples.
#
#   shui usage --name=tmp --summary="temporary file manager" \
#     --direct="tmp <command> [options]" \
#     --interactive="tmp|opens a picker" \
#     --command="clean|move all contents to trash" \
#     --option="-y, --yes|do not ask" \
#     --example="tmp clean --dry-run|list what would be trashed" \
#     --see="ambre tools --help"
#
# The caller declares data and nothing else. Every command that has both forms
# then shows both, in the same place and under the same two words: `direct` for
# the scriptable form, `interactive` for the bare one that opens a picker.
#
# Help is the one output read through a pipe as often as on a terminal
# (`cmd --help | less`, `| grep`), so the text is the design and style only
# reinforces it: bold and muted, no hue, no icon, no box, no rule. With colour
# off the bytes are the layout, which is what tests/fixtures/usage pins.
#
# The middle dot separates a thing from the remark about it. It is the only
# character here above 0x7F, and a non-UTF-8 locale gets a hyphen instead; the
# probe is the one shui.zsh uses to pick the icon set.
if eval ": \$'\\U2713'" 2>/dev/null; then
  _SHUI_USAGE_DOT='·'
else
  _SHUI_USAGE_DOT='-'
fi

# The mode column is as wide as its longest word, `interactive`, so the forms
# of a command align whether it has one mode or both.
typeset -gi _SHUI_USAGE_MODE_WIDTH=11

# A term column never gets narrower than `-h, --help`, the row every Options
# section ends with. Sections whose terms are all short then share one
# description column instead of each landing a few columns off the next.
typeset -gi _SHUI_USAGE_TERM_FLOOR=10

# A description narrower than this is not worth wrapping: one or two words a
# line reads worse than a row the terminal wraps by itself.
typeset -gi _SHUI_USAGE_WRAP_MIN=20

# "<term>|<description>" split at the first pipe; later pipes are part of the
# description. Spaces around that first pipe are dropped, so a caller may align
# its own declarations. Sets reply=(term description).
#
# A term that needs a pipe of its own writes it \| : an example such as
# `cat notes.md | pbcopy` would otherwise lose everything after `cat notes.md`
# to the note. The placeholder is a control character no help text contains.
_shui_usage_split() {
  emulate -L zsh
  setopt extended_glob
  local pipe=$'\x01'
  local value="${1//\\\|/$pipe}"
  if [[ "$value" == *'|'* ]]; then
    reply=("${${value%%\|*}%%[[:space:]]##}" "${${value#*\|}##[[:space:]]##}")
  else
    reply=("$value" "")
  fi
  reply=("${(@)reply//$pipe/|}")
}

# $1 broken at spaces into lines of at most $2 columns. A word longer than the
# width keeps a line to itself rather than being cut. Sets reply to the lines;
# text that already fits comes back untouched, spacing included.
_shui_usage_wrap() {
  emulate -L zsh
  local text="$1"
  local -i width=$2 cur=0 wlen
  reply=("$text")
  (( width < _SHUI_USAGE_WRAP_MIN )) && return
  (( $(_shui_visible_len "$text") <= width )) && return

  reply=()
  local word line=""
  for word in ${=text}; do
    wlen=$(_shui_visible_len "$word")
    if [[ -z "$line" ]]; then
      line="$word"; cur=wlen
    elif (( cur + 1 + wlen > width )); then
      reply+=("$line")
      line="$word"; cur=wlen
    else
      line+=" $word"; (( cur += 1 + wlen ))
    fi
  done
  [[ -n "$line" ]] && reply+=("$line")
}

# Candidate colour passes, behind SHUI_USAGE_STYLE until one is picked; unset
# is the v1.9.0 look. Every pass adds style only: with colour off each variable
# below is empty and the bytes are the fixtures', whatever the number.
#
#   1  one warm point: the name in primary; what you type in accent
#   2  headings in accent; what you type in bold, no second hue
#   3  name and headings in primary; what you type in accent
#
# Shared by the three: a placeholder (`<path>`, `[kind]`) and the brackets of
# an optional part are muted (the placeholder italic too), so "replace me" never rests on hue.
#
# $1 painted as something typed, with its placeholders set apart. Reads the
# caller's `typed`, `hole`, `muted` and `reset`; sets REPLY.
_shui_usage_paint() {
  emulate -L zsh
  local rest="$1" out="" pre
  if [[ -z "${typed}${hole}" ]]; then
    REPLY="$rest"
    return
  fi
  while [[ "$rest" =~ '<[^>]+>|\[[a-z][a-z-]*\]|[][]' ]]; do
    pre="${rest[1,MBEGIN-1]}"
    [[ -n "$pre" ]] && out+="${typed}${pre}${reset}"
    if (( ${#MATCH} == 1 )); then out+="${muted}${MATCH}${reset}"; else out+="${hole}${MATCH}${reset}"; fi
    rest="${rest[MEND+1,-1]}"
  done
  [[ -n "$rest" ]] && out+="${typed}${rest}${reset}"
  REPLY="$out"
}

# One section's rows as a two-column grid, appended to the caller's `lines`.
# Arguments: the terminal width, then term/description pairs. The term column is
# as wide as the widest term here; a description too long for the terminal
# wraps under the description column, never under the term.
_shui_usage_grid() {
  emulate -L zsh
  local -i width=$1 termw=$_SHUI_USAGE_TERM_FLOOR len i=0
  shift

  local term desc extra REPLY
  local -a lens=()
  for term desc in "$@"; do
    len=$(_shui_visible_len "$term")
    lens+=($len)
    (( len > termw )) && termw=len
  done

  for term desc in "$@"; do
    (( i++ ))
    _shui_usage_paint "$term"; term="$REPLY"
    if [[ -z "$desc" ]]; then
      lines+=("  ${term}")
      continue
    fi
    _shui_usage_wrap "$desc" $(( width - termw - 4 ))
    lines+=("  ${term}${(l:termw - lens[i] + 2:):-}${reply[1]}")
    for extra in "${(@)reply[2,-1]}"; do
      lines+=("${(l:termw + 4:):-}${extra}")
    done
  done
}

_shui_usage() {
  emulate -L zsh
  setopt extended_glob

  local name="" summary="" see="" arg REPLY
  local -i help_row=1 width=0 has_name=0 gi
  local -a directs=() interactives=() commands=() options=() examples=()
  local -a group_titles=() group_of=() group_rows=()

  for arg in "$@"; do
    case "$arg" in
      --name=*)        name="${arg#--name=}"; has_name=1 ;;
      --summary=*)     summary="${arg#--summary=}" ;;
      --direct=*)      directs+=("${arg#--direct=}") ;;
      --interactive=*) interactives+=("${arg#--interactive=}") ;;
      --command=*)     commands+=("${arg#--command=}") ;;
      --option=*)      options+=("${arg#--option=}") ;;
      --example=*)     examples+=("${arg#--example=}") ;;
      --group=*)       group_titles+=("${arg#--group=}") ;;
      --row=*)
        if (( ! ${#group_titles} )); then
          echo "shui: usage: --row needs a --group before it" >&2
          return 1
        fi
        group_of+=(${#group_titles})
        group_rows+=("${arg#--row=}") ;;
      --see=*)         see="${arg#--see=}" ;;
      --no-help-row)   help_row=0 ;;
      --width=*)
        if [[ "${arg#--width=}" != [1-9][0-9]# ]]; then
          echo "shui: usage: --width needs a number, got '${arg#--width=}'" >&2
          return 1
        fi
        width="${arg#--width=}" ;;
      *)
        echo "shui: usage: unknown argument '${arg}'" >&2
        echo "Usage: shui usage --name=<cmd> [--summary=<text>] [--direct=<form>]… [--interactive=<form>[|<note>]]…" >&2
        return 1 ;;
    esac
  done

  if (( ! has_name )) || [[ -z "$name" ]]; then
    echo "shui: usage needs --name=<cmd>" >&2
    return 1
  fi

  if (( ! width )); then
    _shui_tty_size
    width=$reply[2]
  fi

  local dot="$_SHUI_USAGE_DOT"
  local bold="$SHUI_BOLD" muted="$SHUI_COLOR_MUTED" reset="$SHUI_RESET"
  local entry line
  local -a lines=() pairs=()

  # Colour before bold: a 16-colour fallback may open with a reset.
  local title="$bold" head="$bold" typed="" hole=""
  case "${SHUI_USAGE_STYLE:-}" in
    1) title="${SHUI_COLOR_PRIMARY}${bold}"; typed="$SHUI_COLOR_ACCENT" ;;
    2) title="${SHUI_COLOR_PRIMARY}${bold}"; head="${SHUI_COLOR_ACCENT}${bold}"; typed="$bold" ;;
    3) title="${SHUI_COLOR_PRIMARY}${bold}"; head="$title"; typed="$SHUI_COLOR_ACCENT" ;;
  esac
  [[ -n "$typed" ]] && hole="${muted}${SHUI_ITALIC}"

  line="${title}${name}${reset}"
  [[ -n "$summary" ]] && line+="${muted} ${dot} ${summary}${reset}"
  lines+=("$line")

  # ── Usage ──────────────────────────────────────────────────────────────────
  # A command that declares no form at all still has one: its own name.
  (( ${#directs} + ${#interactives} )) || directs=("$name")

  lines+=("" "${head}Usage${reset}")
  # A direct form is a synopsis and takes no note, so its pipes are its own:
  # `fmt [--mode=a|b]` is written as it reads.
  for entry in "${(@)directs}"; do
    _shui_usage_paint "$entry"
    lines+=("  ${muted}direct${reset}${(l:_SHUI_USAGE_MODE_WIDTH - 6 + 2:):-}${REPLY}")
  done
  for entry in "${(@)interactives}"; do
    _shui_usage_split "$entry"
    _shui_usage_paint "$reply[1]"
    line="  ${muted}interactive${reset}${(l:_SHUI_USAGE_MODE_WIDTH - 11 + 2:):-}${REPLY}"
    [[ -n "$reply[2]" ]] && line+="${muted} ${dot} ${reply[2]}${reset}"
    lines+=("$line")
  done

  # ── Commands ───────────────────────────────────────────────────────────────
  if (( ${#commands} )); then
    pairs=()
    for entry in "${(@)commands}"; do
      _shui_usage_split "$entry"; pairs+=("$reply[1]" "$reply[2]")
    done
    lines+=("" "${head}Commands${reset}")
    _shui_usage_grid $width "${(@)pairs}"
  fi

  # ── Options ────────────────────────────────────────────────────────────────
  # The help row is appended unless the caller described --help in its own
  # words, or said the command has none.
  pairs=()
  for entry in "${(@)options}"; do
    _shui_usage_split "$entry"; pairs+=("$reply[1]" "$reply[2]")
    [[ "$reply[1]" == *--help* ]] && help_row=0
  done
  (( help_row )) && pairs+=("-h, --help" "show this help")
  if (( ${#pairs} )); then
    lines+=("" "${head}Options${reset}")
    _shui_usage_grid $width "${(@)pairs}"
  fi

  # ── Groups ─────────────────────────────────────────────────────────────────
  local -i ri
  for (( gi = 1; gi <= ${#group_titles}; gi++ )); do
    pairs=()
    for (( ri = 1; ri <= ${#group_rows}; ri++ )); do
      (( group_of[ri] == gi )) || continue
      _shui_usage_split "$group_rows[ri]"; pairs+=("$reply[1]" "$reply[2]")
    done
    (( ${#pairs} )) || continue
    lines+=("" "${head}${group_titles[gi]}${reset}")
    _shui_usage_grid $width "${(@)pairs}"
  done

  # ── Examples ───────────────────────────────────────────────────────────────
  # A command line is never wrapped or padded: it is there to be copied.
  if (( ${#examples} )); then
    lines+=("" "${head}Examples${reset}")
    for entry in "${(@)examples}"; do
      _shui_usage_split "$entry"
      _shui_usage_paint "$reply[1]"
      line="  ${REPLY}"
      [[ -n "$reply[2]" ]] && line+="${muted} ${dot} ${reply[2]}${reset}"
      lines+=("$line")
    done
  fi

  # ── See ────────────────────────────────────────────────────────────────────
  if [[ -n "$see" ]]; then
    [[ "$see" == (#i)see[[:space:]]* ]] || see="See ${see}"
    lines+=("" "${muted}${see}${reset}")
  fi

  print -rl -- "${(@)lines}"
}
