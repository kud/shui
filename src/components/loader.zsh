#!/usr/bin/env zsh

_shui_loader() {
  local style="dots"
  local duration=3
  local msg="Loading"

  while [[ $# -gt 0 ]]; do
    case "$1" in
      --style=*)    style="${1#--style=}";       shift ;;
      --duration=*) duration="${1#--duration=}"; shift ;;
      --)           shift; (( $# )) && msg="${argv[-1]}"; break ;;
      *)            msg="$1";                    shift ;;
    esac
  done

  # Frames return to column 0 with \r, which only reaches the start of the
  # current row: a message wider than the terminal wraps, and each frame then
  # lands a row lower. Cut it to fit, leaving room for the dots or the glyph.
  if [[ -t 1 ]]; then
    local REPLY
    local -a reply
    _shui_tty_size
    _shui_plain "$msg"
    _shui_fit "$REPLY" $(( reply[2] - 4 ))
    msg="$REPLY"
  fi

  # Without motion: the message once for the duration, no frames.
  if ! _shui_motion; then
    printf '\r%s%s%s' "$SHUI_COLOR_INFO" "$msg" "$SHUI_RESET"
    sleep "$duration"
    style=none
  fi

  case "$style" in
    dots)
      local end=$(( EPOCHSECONDS + duration ))
      local i=0
      while (( EPOCHSECONDS < end )); do
        local dots=$(( (i % 3) + 1 ))
        local dot_str=""
        local d
        for ((d=0; d<dots; d++)); do dot_str+="."; done
        printf '\r%s%s%s' "$SHUI_COLOR_INFO" "${msg}${dot_str}" "$SHUI_RESET"
        sleep 0.4
        (( i++ ))
      done
      ;;
    pulse)
      local end=$(( EPOCHSECONDS + duration ))
      while (( EPOCHSECONDS < end )); do
        printf '\r%s%s%s' "$SHUI_BOLD" "$msg" "$SHUI_RESET"
        sleep 0.3
        printf '\r%s%s%s' "$SHUI_DIM" "$msg" "$SHUI_RESET"
        sleep 0.3
      done
      ;;
    spinner)
      local frames=("${SHUI_SPEC_SPINNER_FRAMES[@]}")
      local end=$(( EPOCHSECONDS + duration ))
      local i=0
      while (( EPOCHSECONDS < end )); do
        printf '\r%s%s%s %s' "$SHUI_COLOR_INFO" "${frames[$((i % ${#frames[@]} + 1))]}" "$SHUI_RESET" "$msg"
        sleep 0.1
        (( i++ ))
      done
      ;;
  esac

  printf '\r\033[K'
}
