#!/usr/bin/env zsh

_shui_banner() {
  local -a reply
  _shui_positional "$@"
  local type="${reply[1]}"
  local -a content_lines=("${(@)reply[2,-1]}")

  local color icon
  case "$type" in
    warning) color="$SHUI_COLOR_WARNING"; icon="$SHUI_ICON_WARNING" ;;
    error)   color="$SHUI_COLOR_ERROR";   icon="$SHUI_ICON_ERROR"   ;;
    success) color="$SHUI_COLOR_SUCCESS"; icon="$SHUI_ICON_SUCCESS" ;;
    info|*)  color="$SHUI_COLOR_INFO";    icon="$SHUI_ICON_INFO"    ;;
  esac

  local bar="${color}▌${SHUI_RESET}"
  printf '\n%s\n' "$bar"
  # An empty glyph (SHUI_ICONS=none) takes its cell and its gutter with it, and
  # the lines below follow the title in rather than staying indented under a
  # cell that is not there.
  local first=true indent="     " line
  [[ -z "$icon" ]] && indent="  "
  for line in "${content_lines[@]}"; do
    if $first; then
      if [[ -n "$icon" ]]; then
        printf '%s  %s%s%s  %s\n' "$bar" "${color}${SHUI_BOLD}" "$icon" "${SHUI_RESET}" "$line"
      else
        printf '%s  %s\n' "$bar" "$line"
      fi
      first=false
    else
      printf '%s%s%s\n' "$bar" "$indent" "$line"
    fi
  done
  printf '%s\n\n' "$bar"
}
