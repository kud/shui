#!/usr/bin/env zsh

_SHUI_REQUIRED_TOKENS=(
  SHUI_RESET
  SHUI_BOLD
  SHUI_DIM
  SHUI_ITALIC
  SHUI_UNDERLINE
  SHUI_STRIKETHROUGH

  # The spec's colour roles (src/tokens/spec.zsh), set by _shui_theme_roles.
  SHUI_COLOR_ACCENT
  SHUI_COLOR_SUCCESS
  SHUI_COLOR_WARNING
  SHUI_COLOR_ERROR
  SHUI_COLOR_INFO
  SHUI_COLOR_GROUP
  SHUI_COLOR_LINK
  SHUI_COLOR_ADDED
  SHUI_COLOR_REMOVED
  SHUI_COLOR_SECONDARY
  SHUI_COLOR_MUTED
  SHUI_COLOR_DIM
  SHUI_COLOR_TRACK
  SHUI_COLOR_HEADING
  SHUI_INK_BLACK
  SHUI_INK_WHITE

  SHUI_BG_ACCENT
  SHUI_BG_SUCCESS
  SHUI_BG_WARNING
  SHUI_BG_ERROR
  SHUI_BG_INFO
  SHUI_BG_GROUP
  SHUI_BG_MUTED

  # Deprecated hue names, aliases of their role for one release.
  SHUI_COLOR_PRIMARY
  SHUI_COLOR_DANGER
  SHUI_COLOR_CYAN
  SHUI_COLOR_WHITE
  SHUI_COLOR_MAGENTA
  SHUI_COLOR_BOLD_WHITE
  SHUI_BG_PRIMARY

  SHUI_ICON_SUCCESS
  SHUI_ICON_ERROR
  SHUI_ICON_WARNING
  SHUI_ICON_INFO
  SHUI_ICON_BULLET
  SHUI_ICON_ARROW
  SHUI_ICON_CHECK
  SHUI_ICON_CROSS
)

_shui_validate_theme() {
  local missing=()
  local token
  for token in "${_SHUI_REQUIRED_TOKENS[@]}"; do
    typeset -p "$token" &>/dev/null || missing+=("$token")
  done

  if [[ ${#missing[@]} -gt 0 ]]; then
    echo "shui: broken theme '${_SHUI_THEME}' — missing tokens:" >&2
    for t in "${missing[@]}"; do echo "  • $t" >&2; done
    return 1
  fi
}
