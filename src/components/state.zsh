#!/usr/bin/env zsh

# The one map from a state name to its colour and its shape, shared by `kv`,
# `tally` and `list` so a state looks the same wherever it appears.
#
# Sets `reply=(<colour> <glyph>)`; the caller declares `local -a reply`. Returns 1
# for an unknown state so each component can name it in its own error.
#
# The glyph can be empty (SHUI_ICONS=none blanks every icon) and the colour can
# be empty (NO_COLOR, a pipe). Neither may be the only carrier of meaning, so the
# components that use this always print a word beside the shape.
_shui_state_style() {
  case "$1" in
    success) reply=("$SHUI_COLOR_SUCCESS" "$SHUI_ICON_SUCCESS")      ;;
    error)   reply=("$SHUI_COLOR_ERROR"   "$SHUI_ICON_ERROR")        ;;
    warning) reply=("$SHUI_COLOR_WARNING" "$SHUI_ICON_WARNING")      ;;
    info)    reply=("$SHUI_COLOR_INFO"    "$SHUI_ICON_INFO")         ;;
    muted)   reply=("$SHUI_COLOR_MUTED"   "$SHUI_ICON_CIRCLE_EMPTY") ;;
    *)       return 1 ;;
  esac
}

# A flag value that must be a non-negative integer. Prints the shui error and
# returns 1 otherwise, so callers can `|| return 1`.
_shui_require_count() {
  local flag="$1" value="$2"
  [[ "$value" == <-> ]] && return 0
  echo "shui: ${flag} must be a whole number, got '${value}'" >&2
  return 1
}
