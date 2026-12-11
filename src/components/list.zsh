#!/usr/bin/env zsh

# A bulleted list, optionally under a header that names the state and the count.
#
#   shui list --state=error --label="casks failed" firefox zoom
#
#   ✗ casks failed (2)
#     › firefox
#     › zoom
#
#   shui list node bun python
#
#     › node
#     › bun
#     › python
#
# Why: `shui message error "2 cask(s) failed: firefox zoom"` puts every name on
# one line, where a long list wraps mid-word and nothing lines up. One item per
# line is scannable and copyable.
#
# The state lives on the header (shape + word + count), never on the items
# alone: an item list under --state with no --label still gets the state glyph
# on each line, but the word that explains it is the caller's to give — pass
# --label whenever the state means something the items do not say themselves.
#
# Nothing is printed for an empty list, not even the header: "0 failed" with no
# items is the case a caller should not have to guard.

_shui_list() {
  local indent=2 state="" label=""
  local -a items=()

  while [[ $# -gt 0 ]]; do
    case "$1" in
      --indent=*) indent="${1#--indent=}"; shift ;;
      --state=*)  state="${1#--state=}";   shift ;;
      --label=*)  label="${1#--label=}";   shift ;;
      --)         shift; items+=("$@");    break ;;
      *)          items+=("$1");           shift ;;
    esac
  done

  _shui_require_count --indent "$indent" || return 1

  local -a reply=("" "")
  if [[ -n "$state" ]] && ! _shui_state_style "$state"; then
    echo "shui: unknown list state '${state}'" >&2
    return 1
  fi
  local color="${reply[1]}" glyph="${reply[2]}"

  (( ${#items} == 0 )) && return 0

  # A blank bullet (SHUI_ICONS=none) would leave items floating on whitespace;
  # a hyphen is the plainest mark that still reads as a list.
  local bullet="${SHUI_ICON_BULLET:--}"
  local item_indent=$indent

  if [[ -n "$label" ]]; then
    printf '%*s%s%s%s%s%s%s (%d)%s\n' "$indent" "" \
      "$color" "${glyph:+$glyph }" "$SHUI_RESET" \
      "$SHUI_BOLD" "$label" "$SHUI_RESET$SHUI_COLOR_MUTED" "${#items}" "$SHUI_RESET"
    (( item_indent += 2 ))
  elif [[ -n "$glyph" ]]; then
    # No header to carry the state, so each item carries the shape itself.
    bullet="$glyph"
  fi

  local item mark_color="$SHUI_COLOR_MUTED"
  [[ -z "$label" && -n "$state" ]] && mark_color="$color"

  for item in "${items[@]}"; do
    printf '%*s%s%s%s %s\n' "$item_indent" "" "$mark_color" "$bullet" "$SHUI_RESET" "$item"
  done
}
