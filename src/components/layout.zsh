#!/usr/bin/env zsh

_shui_layout() {
  local type="$1"; shift
  local -a reply
  case "$type" in
    section|subtitle|subsection|spacer) _shui_positional "$@"; set -- "${reply[@]}" ;;
  esac

  case "$type" in
    section)
      echo -e "\n${SHUI_BOLD}${*}${SHUI_RESET}"
      ;;
    subtitle)
      echo -e "\n${SHUI_COLOR_WARNING}${SHUI_BOLD}${*}${SHUI_RESET}"
      ;;
    subsection)
      echo -e - "${SHUI_COLOR_HEADING}${SHUI_BOLD}${SHUI_ICON_BULLET:+${SHUI_ICON_BULLET} }${*}${SHUI_RESET}"
      ;;
    divider)
      local char="─" width="$_SHUI_TERMINAL_WIDTH" color="$SHUI_COLOR_MUTED"
      while [[ $# -gt 0 ]]; do
        case "$1" in
          --char=*)  char="${1#--char=}";  shift ;;
          --width=*) width="${1#--width=}"; shift ;;
          --color=*)
            case "${1#--color=}" in
              success) color="$SHUI_COLOR_SUCCESS" ;;
              error)   color="$SHUI_COLOR_ERROR"   ;;
              warning) color="$SHUI_COLOR_WARNING" ;;
              info)    color="$SHUI_COLOR_INFO"    ;;
              primary) color="$SHUI_COLOR_ACCENT"  ;;
              accent)  color="$SHUI_COLOR_ACCENT"  ;;
              muted)   color="$SHUI_COLOR_MUTED"   ;;
            esac
            shift ;;
          --) break ;;
          *) shift ;;
        esac
      done
      printf '%s' "$color"
      _shui_repeat "$char" "$width"
      printf '%s\n' "${SHUI_RESET}"
      ;;
    hr)
      printf '%s' "${SHUI_COLOR_ACCENT}"
      _shui_repeat "─" 40
      printf '%s\n' "${SHUI_RESET}"
      ;;
    fence)
      # A labelled rule: ── label ─────────────────────
      #
      # --color= tints the LABEL only; the rule always stays muted. The label is
      # the signal, the rule is structure — colouring both makes the divider
      # shout louder than the thing it introduces. Mirrors ink-ui's Header,
      # which pairs a bold title with a dim subtitle.
      local label="" char="─" color="$SHUI_COLOR_MUTED" label_color=""
      while [[ $# -gt 0 ]]; do
        case "$1" in
          --char=*)  char="${1#--char=}";  shift ;;
          --color=*)
            case "${1#--color=}" in
              success) label_color="$SHUI_COLOR_SUCCESS" ;;
              error)   label_color="$SHUI_COLOR_ERROR"   ;;
              warning) label_color="$SHUI_COLOR_WARNING" ;;
              info)    label_color="$SHUI_COLOR_INFO"    ;;
              primary) label_color="$SHUI_COLOR_ACCENT"  ;;
              accent)  label_color="$SHUI_COLOR_ACCENT"  ;;
              muted)   label_color="$SHUI_COLOR_MUTED"   ;;
            esac
            shift ;;
          --) shift; [[ -z "$label" && $# -gt 0 ]] && label="$1"; break ;;
          *) [[ -z "$label" ]] && label="$1"; shift ;;
        esac
      done

      if [[ -n "$label" ]]; then
        local prefix_len=$(( ${#label} + 4 ))
        local trail_len=$(( _SHUI_TERMINAL_WIDTH - prefix_len ))
        [[ $trail_len -lt 2 ]] && trail_len=2
        printf '%s%s %s%s%s%s %s%s%s\n' \
          "$color" "$(_shui_repeat "$char" 2)" \
          "${label_color:-$color}" "${label_color:+$SHUI_BOLD}" "$label" "$SHUI_RESET" \
          "$color" "$(_shui_repeat "$char" $trail_len)" "$SHUI_RESET"
      else
        printf '%s' "$color"
        _shui_repeat "$char" "$_SHUI_TERMINAL_WIDTH"
        printf '%s\n' "$SHUI_RESET"
      fi
      ;;
    spacer)
      local n="${1:-1}" i
      for ((i=0; i<n; i++)); do echo; done
      ;;
    center-text)
      _shui_positional "$@"
      local text="${reply[1]}" width="${reply[2]:-$_SHUI_TERMINAL_WIDTH}"
      if [[ "$1" != -- && "$2" == --width=* ]]; then width="${2#--width=}"; fi
      local text_len=$(_shui_visible_len "$text")
      local pad=$(( (width - text_len) / 2 ))
      [[ $pad -lt 0 ]] && pad=0
      _shui_repeat " " "$pad"
      printf '%s\n' "$text"
      ;;
  esac
}
