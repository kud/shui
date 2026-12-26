#!/usr/bin/env zsh

_shui_box() {
  local title="" line
  local -a content_lines=()
  local -i literal=0

  # After `--` every argument is content, however it is spelt.
  while [[ $# -gt 0 ]]; do
    case "$literal$1" in
      0--)       literal=1; shift ;;
      0--title=*) title="${1#--title=}"; shift ;;
      0--title)   title="$2"; shift 2 ;;
      *)
        while IFS=$'\n' read -r line; do
          content_lines+=("$line")
        done <<< "$(echo -e "$1")"
        shift ;;
    esac
  done

  # A content row is │ + 2 spaces + inner + 2 spaces + │, i.e. the full terminal
  # width; the horizontal rules between the corners must span inner + 4 to meet it.
  local inner=$(( _SHUI_TERMINAL_WIDTH - 6 ))
  local rule=$(( inner + 4 ))

  if [[ -n "$title" ]]; then
    local title_len=$(_shui_visible_len "$title")
    local left=$(( (rule - title_len - 2) / 2 ))
    local right=$(( rule - title_len - 2 - left ))
    printf '%s' "${SHUI_COLOR_MUTED}┌"
    _shui_repeat "─" "$left"
    printf ' %s%s%s%s ' "${SHUI_COLOR_ACCENT}${SHUI_BOLD}" "$title" "${SHUI_RESET}${SHUI_COLOR_MUTED}"
    _shui_repeat "─" "$right"
    printf '┐%s\n' "${SHUI_RESET}"
  else
    printf '%s' "${SHUI_COLOR_MUTED}┌"
    _shui_repeat "─" "$rule"
    printf '┐%s\n' "${SHUI_RESET}"
  fi

  local vis_len pad
  for line in "${content_lines[@]}"; do
    vis_len=$(_shui_visible_len "$line")
    pad=$(( inner - vis_len ))
    [[ $pad -lt 0 ]] && pad=0
    printf '%s' "${SHUI_COLOR_MUTED}│${SHUI_RESET}  ${line}"
    _shui_repeat " " "$pad"
    printf '  %s\n' "${SHUI_COLOR_MUTED}│${SHUI_RESET}"
  done

  printf '%s' "${SHUI_COLOR_MUTED}└"
  _shui_repeat "─" "$rule"
  printf '┘%s\n' "${SHUI_RESET}"
}
