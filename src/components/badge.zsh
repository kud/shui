#!/usr/bin/env zsh

# `prod` is the loud one: bold, black on orange, uppercase, the text defaulting
# to PROD. Fill, capitals and weight carry it, so without colour it still reads
# as [PROD] where the others stay as written.
_shui_badge() {
  local -a reply
  _shui_positional "$@"
  local type="${reply[1]}" text="${reply[2]}"
  [[ "$type" == prod ]] && text="${(U)${text:-prod}}"

  { [[ -n "${NO_COLOR:-}" ]] || (( _SHUI_COLOR_DEPTH == 0 )) } && { printf '[%s]' "$text"; return; }
  # A theme with no colour (plain) has no reset: prod would be left unclosed.
  [[ "$type" == prod && -z "$SHUI_RESET" ]] && { printf '[%s]' "$text"; return; }

  local bg fg

  case "$type" in
    success) bg="$SHUI_BG_SUCCESS"; fg="\033[38;5;0m"  ;;
    error)   bg="$SHUI_BG_ERROR";   fg="\033[38;5;15m" ;;
    warning) bg="$SHUI_BG_WARNING"; fg="\033[38;5;0m"  ;;
    info)    bg="$SHUI_BG_INFO";    fg="\033[38;5;15m" ;;
    primary) bg="$SHUI_BG_PRIMARY"; fg="\033[38;5;0m"  ;;
    muted)   bg="$SHUI_BG_MUTED";   fg="\033[38;5;15m" ;;
    prod)    bg=$(_shui_bg_color "48;5;208" "43"); fg="\033[1;30m" ;;
    *)       bg="$SHUI_BG_MUTED";   fg="\033[38;5;15m" ;;
  esac

  printf "${bg}${fg} %s ${SHUI_RESET}" "$text"
}
