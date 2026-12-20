#!/usr/bin/env zsh

# shui pill VARIANT TEXT — a rounded label, as the CLI design system's pill
# spec (tests/spec/pill). Variants are the spec's roles: success, error,
# warning, info, accent, muted, group; fills and inks come from the theme's
# SHUI_PILL_FILL / SHUI_PILL_INK. Older names stay as aliases. A number 0–255
# is a raw fill, outside the spec.
_shui_pill() {
  local -a reply
  _shui_positional "$@"
  local type="${reply[1]}" text="${reply[2]}"

  { [[ -n "${NO_COLOR:-}" ]] || (( _SHUI_COLOR_DEPTH == 0 )) } && { printf '[%s]' "$text"; return; }

  local variant fill ink
  case "$type" in
    success|done)           variant=success ;;
    error|danger|critical)  variant=error ;;
    warning)                variant=warning ;;
    info|minor)             variant=info ;;
    accent|primary|major)   variant=accent ;;
    group)                  variant=group ;;
    muted|default|patch)    variant=muted ;;
    white|light)            fill=255 ink=16 ;;
    <0-255>)                fill=$type ink=231 ;;
    *)                      variant=muted ;;
  esac
  if [[ -n "$variant" ]]; then
    fill=${SHUI_PILL_FILL[$variant]:-240} ink=${SHUI_PILL_INK[$variant]:-231}
  fi

  local reset=$'\e[0m' fg=$'\e[38;5;'${fill}'m'

  # No caps in this glyph set: the word in brackets, painted in the fill.
  [[ -z "${SHUI_ICON_PL_CAP_LEFT:-}" ]] && { printf '%s' "${fg}[${text}]${reset}"; return; }

  local bg=$'\e[48;5;'${fill}'m' text_fg=$'\e[38;5;'${ink}'m'
  printf '%s' "${reset}${fg}${SHUI_ICON_PL_CAP_LEFT}${bg}${text_fg}${text}${reset}${fg}${SHUI_ICON_PL_CAP_RIGHT}${reset}"
}
