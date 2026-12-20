#!/usr/bin/env zsh

# `prod` is the loud one: bold, black on orange, uppercase, the text defaulting
# to PROD. Fill, capitals and weight carry it, so without colour it still reads
# as [PROD] where the others stay as written.
_shui_badge() {
  local -a reply
  _shui_positional "$@"
  local type="${reply[1]}" text="${reply[2]}"
  [[ "$type" == prod ]] && text="${(U)${text:-prod}}"

  { [[ -n "${NO_COLOR:-}" ]] || (( _SHUI_COLOR_DEPTH == 0 )) } && { printf '[%s]' "$text"; return; }
  # A theme with no colour (plain) has no reset: prod would be left unclosed.
  [[ "$type" == prod && -z "$SHUI_RESET" ]] && { printf '[%s]' "$text"; return; }

  # Fills are the spec's roles and inks the pill spec's choice per variant
  # (SHUI_PILL_INK), so a badge and a pill of one variant read alike.
  local bg fg variant

  case "$type" in
    success)        variant=success ;;
    error)          variant=error ;;
    warning)        variant=warning ;;
    info)           variant=info ;;
    accent|primary) variant=accent ;;
    group)          variant=group ;;
    prod)           bg="$SHUI_BG_ACCENT"; fg="$(_shui_color "1;38;5;16" "1;30")" ;;
    *)              variant=muted ;;
  esac
  if [[ -n "$variant" ]]; then
    local fill="SHUI_BG_${(U)variant}"
    bg=${(P)fill}
    (( ${SHUI_PILL_INK[$variant]:-231} == ${SHUI_SPEC_INK256[black]} )) && fg=$SHUI_INK_BLACK || fg=$SHUI_INK_WHITE
  fi

  printf "${bg}${fg} %s ${SHUI_RESET}" "$text"
}
