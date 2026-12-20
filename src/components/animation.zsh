#!/usr/bin/env zsh

_shui_animation() {
  local type="$1"; shift

  case "$type" in
    typewriter)
      local delay=0.03
      local color="$SHUI_COLOR_ACCENT"
      local text=""
      while [[ $# -gt 0 ]]; do
        case "$1" in
          --delay=*)
            delay="${1#--delay=}"; shift ;;
          --color=*)
            case "${1#--color=}" in
              success) color="$SHUI_COLOR_SUCCESS" ;;
              error)   color="$SHUI_COLOR_ERROR"   ;;
              warning) color="$SHUI_COLOR_WARNING" ;;
              info)    color="$SHUI_COLOR_INFO"    ;;
              muted)   color="$SHUI_COLOR_MUTED"   ;;
              accent)  color="$SHUI_COLOR_ACCENT"  ;;
              primary) color="$SHUI_COLOR_ACCENT"  ;;
            esac
            shift ;;
          --) shift; (( $# )) && text="${argv[-1]}"; break ;;
          *) text="$1"; shift ;;
        esac
      done
      local ch i
      printf '%s' "$color"
      # Without motion the text lands whole, as the last frame would.
      _shui_motion || { printf '%s%s\n' "$text" "$SHUI_RESET"; return; }
      for ((i=1; i<=${#text}; i++)); do
        ch="${text[$i]}"
        printf '%s' "$ch"
        sleep "$delay"
      done
      printf '%s\n' "$SHUI_RESET"
      ;;
    fade-in)
      local steps=5
      local text=""
      while [[ $# -gt 0 ]]; do
        case "$1" in
          --steps=*) steps="${1#--steps=}"; shift ;;
          --)        shift; (( $# )) && text="${argv[-1]}"; break ;;
          *)         text="$1";            shift ;;
        esac
      done
      local s
      _shui_motion || steps=0
      # The fade redraws with \r, which only reaches the start of the current row:
      # text wider than the terminal wraps, and each step would land a row lower.
      # Such text skips the fade and is printed once.
      if [[ -t 1 ]]; then
        local REPLY
        local -a reply
        _shui_tty_size
        _shui_plain "$text"
        (( ${(m)#REPLY} >= reply[2] )) && steps=0
      fi
      for ((s=0; s<steps; s++)); do
        printf '\r%s%s%s' "$SHUI_DIM" "$text" "$SHUI_RESET"
        sleep 0.1
      done
      printf '\r%s\n' "$text"
      ;;
  esac
}
