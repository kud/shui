#!/usr/bin/env zsh

# A one-line summary of counts, one segment per state.
#
#   shui tally success:3:new success:2:updated warning:1:"left as-is" error:0:failed
#
#   ✓ 3 new · ✓ 2 updated · ⚠ 1 left as-is
#
# Each segment is shape + count + word. The word carries the meaning, so the
# line reads the same with colour stripped, piped, or under SHUI_ICONS=none; the
# shape and colour only reinforce it.
#
# Zero segments are dropped by default: "0 failed" is noise on a good run, and
# the absence of the word is the news. --zero keeps them. When every count is
# zero the line says --empty instead (default "nothing to do"), muted, so a
# caller never prints a bare glyph or an empty line.
#
# The words are the caller's: shui does not pluralise. Say "file(s)" or pick a
# word that needs no plural ("new", "updated", "failed").

_shui_tally() {
  local indent=0 keep_zero=false empty="nothing to do"
  local -a segments=()

  while [[ $# -gt 0 ]]; do
    case "$1" in
      --indent=*) indent="${1#--indent=}"; shift ;;
      --zero)     keep_zero=true;          shift ;;
      --empty=*)  empty="${1#--empty=}";   shift ;;
      --)         shift; segments+=("$@"); break ;;
      *)          segments+=("$1");        shift ;;
    esac
  done

  _shui_require_count --indent "$indent" || return 1

  local -a parts=() reply
  local seg state rest count word dot=" ·"
  # The ascii set promises 7-bit output; a comma keeps that promise.
  [[ $_SHUI_ICONS == ascii ]] && dot=","
  local sep="${SHUI_COLOR_MUTED}${dot} ${SHUI_RESET}"

  for seg in "${segments[@]}"; do
    state="${seg%%:*}" rest="${seg#*:}"
    count="${rest%%:*}" word="${rest#*:}"

    if [[ "$seg" != *:*:* ]]; then
      echo "shui: tally segment must be <state>:<count>:<word>, got '${seg}'" >&2
      return 1
    fi
    if ! _shui_state_style "$state"; then
      echo "shui: unknown tally state '${state}'" >&2
      return 1
    fi
    if [[ "$count" != <-> ]]; then
      echo "shui: tally count must be a whole number, got '${count}' in '${seg}'" >&2
      return 1
    fi

    (( count == 0 )) && ! $keep_zero && continue

    # Glyph and count take the colour; the word stays in the default ink so a
    # long line is still easy to read.
    parts+=("${reply[1]}${reply[2]:+${reply[2]} }${count}${SHUI_RESET} ${word}")
  done

  if (( ${#parts} == 0 )); then
    printf '%*s%s%s%s\n' "$indent" "" "$SHUI_COLOR_MUTED" "$empty" "$SHUI_RESET"
    return 0
  fi

  printf '%*s%s\n' "$indent" "" "${(pj:$sep:)parts}"
}
