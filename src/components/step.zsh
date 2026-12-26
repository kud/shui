#!/usr/bin/env zsh

_SHUI_TOTAL_STEPS=0
_SHUI_CURRENT_STEP=0

_shui_step() {
  local type="$1" REPLY; shift
  local -a reply
  _shui_positional "$@"; set -- "${reply[@]}"

  case "$type" in
    set-total-steps)
      _SHUI_TOTAL_STEPS="$1"
      _SHUI_CURRENT_STEP=0
      ;;
    next-step)
      local msg="$1"
      (( _SHUI_CURRENT_STEP++ ))
      _shui_icon_cell "$SHUI_COLOR_INFO" "$SHUI_ICON_ARROW"
      echo -e "${SHUI_COLOR_MUTED}[${_SHUI_CURRENT_STEP}/${_SHUI_TOTAL_STEPS}]${SHUI_RESET} ${REPLY}${msg}"
      ;;
  esac
}
