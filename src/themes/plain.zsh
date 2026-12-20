#!/usr/bin/env zsh
#
# plain theme — no colour, text and ASCII icons only
# equivalent to NO_COLOR; safe for CI, logs, and non-interactive use
#

source "${SHUI_DIR}/src/themes/default.zsh"

SHUI_RESET=""
SHUI_BOLD=""
SHUI_DIM=""
SHUI_ITALIC=""
SHUI_UNDERLINE=""
SHUI_STRIKETHROUGH=""

_shui_theme_roles 0
SHUI_COLOR_HEADING=""

SHUI_ICON_SUCCESS="✓"
SHUI_ICON_ERROR="✗"
SHUI_ICON_WARNING="!"
SHUI_ICON_INFO="i"
SHUI_ICON_BULLET=">"
SHUI_ICON_ARROW="->"
SHUI_ICON_CHECK="✓"
SHUI_ICON_CROSS="✗"
