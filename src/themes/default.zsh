#!/usr/bin/env zsh
#
# default theme — the CLI design system's colour roles (src/tokens/spec.zsh,
# generated from the spec's tokens.json and checked by tests/test-spec.zsh), at
# the terminal's depth: each role's 256 index, or its 16-colour index below 256.
# Colours are named by role (SHUI_COLOR_SUCCESS, SHUI_COLOR_ACCENT…), never by
# hue; the old hue names are aliases of their role for one release.
# Every escape goes through _shui_sgr or _shui_role_sgr, so NO_COLOR and a pipe
# strip it too.
#

SHUI_RESET=$(_shui_sgr 0)
SHUI_BOLD=$(_shui_sgr 1)
SHUI_DIM=$(_shui_sgr 2)
SHUI_ITALIC=$(_shui_sgr 3)
SHUI_UNDERLINE=$(_shui_sgr 4)
SHUI_STRIKETHROUGH=$(_shui_sgr 9)

_shui_theme_roles

# Headings shui draws in a hue (usage's section heads, subsection) keep their
# blue until the spec's heading tiers land: the spec has no role for them yet,
# and borrowing a state colour would read as one.
SHUI_COLOR_HEADING=$(_shui_color "38;5;110" "36")

# Pill fills and inks as ANSI 256 indices, from the CLI design system tokens
# (tests/spec, checked by tests/test-spec.zsh). The spec chooses the ink per
# variant, so nothing is measured at render time: since spec v0.4.0 every
# variant takes black ink, which reaches 4.5:1 on each fill where white does not.
# Black is index 16, not 0 (spec v0.4.1): 0 to 15 are the terminal palette, which
# themes repaint, while 16 stays #000000 whatever the theme.
typeset -gA SHUI_PILL_FILL=(
  success 79  error 203  warning 220  info 117  accent 208  muted 247 group 176
)
typeset -gA SHUI_PILL_INK=(
  success 16  error 16   warning 16   info 16   accent 16   muted 16  group 16
)
