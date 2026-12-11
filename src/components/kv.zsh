#!/usr/bin/env zsh

# An aligned key/value block.
#
#   shui kv Profile default-release Version 128.0 Path ~/Library/…
#
#     Profile  default-release
#     Version  128.0
#     Path     ~/Library/…
#
# Why not `row`: a row is one decision reported as it happens, with a fixed tag
# column. This is a block of facts known up front, so it measures its own keys
# and aligns every value to the longest one.
#
# The value is what you read, so it stays bright and the key is muted — the
# reverse of `row`, where the name is the thing you scan for. No colon: the
# alignment already says which is which, and it survives colour being stripped.
#
# Values may carry escapes (`$(shui badge …)`); widths are measured visibly.

_shui_kv() {
  local indent=2 key_width=""
  local -a args=()

  while [[ $# -gt 0 ]]; do
    case "$1" in
      --indent=*)    indent="${1#--indent=}";       shift ;;
      --key-width=*) key_width="${1#--key-width=}"; shift ;;
      --)            shift; args+=("$@"); break ;;
      *)             args+=("$1"); shift ;;
    esac
  done

  _shui_require_count --indent "$indent" || return 1
  [[ -n "$key_width" ]] && { _shui_require_count --key-width "$key_width" || return 1; }

  (( ${#args} == 0 )) && return 0
  if (( ${#args} % 2 )); then
    echo "shui: kv takes key/value pairs, got an odd number of arguments (${#args})" >&2
    return 1
  fi

  local -i i width=0 len
  if [[ -n "$key_width" ]]; then
    width=$key_width
  else
    for (( i = 1; i <= ${#args}; i += 2 )); do
      len=$(_shui_visible_len "${args[i]}")
      (( len > width )) && width=$len
    done
  fi

  local pad key value
  for (( i = 1; i <= ${#args}; i += 2 )); do
    key="${args[i]}" value="${args[i+1]}"
    len=$(_shui_visible_len "$key")
    pad=$(_shui_repeat " " $(( width > len ? width - len : 0 )))
    # Two spaces after the padded key, not one: a key that fills its width must
    # still read as separate from its value (see the same reasoning in row.zsh).
    printf '%*s%s%s%s%s  %s\n' "$indent" "" "$SHUI_COLOR_MUTED" "$key" "$SHUI_RESET" "$pad" "$value"
  done
}
