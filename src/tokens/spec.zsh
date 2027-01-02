#!/usr/bin/env zsh
#
# GENERATED from kud/cli-design-system v0.10.0 (foundations/tokens.json) by
# scripts/sync-spec.zsh — do not edit. Take a new spec version with
# `zsh scripts/sync-spec.zsh <tag>` and commit the result.
#

typeset -g SHUI_SPEC_VERSION='v0.10.0'

# Colour roles, in the spec's order.
typeset -ga SHUI_SPEC_ROLES=(accent success warning error info group link added removed text secondary muted dim track bar barMuted trackHighlight selection)

# Role → the suffix of its SHUI_COLOR_* and SHUI_BG_* tokens.
typeset -gA SHUI_SPEC_ROLE_TOKEN=(
  accent ACCENT
  success SUCCESS
  warning WARNING
  error ERROR
  info INFO
  group GROUP
  link LINK
  added ADDED
  removed REMOVED
  text TEXT
  secondary SECONDARY
  muted MUTED
  dim DIM
  track TRACK
  bar BAR
  barMuted BAR_MUTED
  trackHighlight TRACK_HIGHLIGHT
  selection SELECTION
)

typeset -gA SHUI_SPEC_ANSI256=(
  accent '208'
  success '79'
  warning '220'
  error '203'
  info '117'
  group '176'
  link '111'
  added '78'
  removed '203'
  text '252'
  secondary '250'
  muted '247'
  dim '245'
  track '236'
  bar '252'
  barMuted '247'
  trackHighlight ''
  selection ''
)

typeset -gA SHUI_SPEC_ANSI16=(
  accent '3'
  success '2'
  warning '11'
  error '1'
  info '6'
  group '5'
  link '4'
  added '2'
  removed '1'
  text '7'
  secondary '7'
  muted '8'
  dim '8'
  track '8'
  bar '15'
  barMuted '7'
  trackHighlight '8'
  selection '8'
)

# Inks: text drawn on a filled ground (pills, badges).
typeset -gA SHUI_SPEC_INK256=(
  black '16'
  white '231'
)

typeset -gA SHUI_SPEC_INK16=(
  black '0'
  white '15'
)

# Motion: the spinner's frames and pace.
typeset -ga SHUI_SPEC_SPINNER_FRAMES=('⠋' '⠙' '⠹' '⠸' '⠼' '⠴' '⠦' '⠧' '⠇' '⠏')
typeset -gi SHUI_SPEC_SPINNER_INTERVAL_MS=80
