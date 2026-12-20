#!/usr/bin/env zsh
#
# minimal theme — the same roles pinned to their 16-colour index, so the
# terminal's own palette paints every one of them.
#

source "${SHUI_DIR}/src/themes/default.zsh"

(( _SHUI_COLOR_DEPTH )) && _shui_theme_roles 16
SHUI_COLOR_HEADING=$(_shui_sgr "36")
