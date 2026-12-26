#!/usr/bin/env zsh

_shui_message() {
  local type="$1" msg REPLY
  local -a reply
  shift
  _shui_positional "$@"
  msg="${reply[1]}"
  local icon color

  case "$type" in
    success) icon="$SHUI_ICON_SUCCESS" color="$SHUI_COLOR_SUCCESS" ;;
    error)   icon="$SHUI_ICON_ERROR"   color="$SHUI_COLOR_ERROR"   ;;
    warning) icon="$SHUI_ICON_WARNING" color="$SHUI_COLOR_WARNING" ;;
    info)    icon="$SHUI_ICON_INFO"    color="$SHUI_COLOR_INFO"    ;;
  esac

  if [[ "$type" == (error|warning) ]]; then
    _shui_message_lines "$color" "$icon" "$msg" >&2
  else
    _shui_message_lines "$color" "$icon" "$msg"
  fi
}

# The message behind its icon cell, wrapped at a word for the terminal on
# stdout, later lines hanging under the first word. The caller redirects, so
# stdout here is where the message goes.
_shui_message_lines() {
  local color="$1" icon="$2" msg="$3" line REPLY
  local -a reply
  _shui_icon_cell "$color" "$icon"
  local cell="$REPLY"
  _shui_cols_of 1
  _shui_wrap_hang $REPLY "$cell" "$msg"
  for line in "${reply[@]}"; do echo -e - "$line"; done
}

_shui_message_dispatch() {
  local type="$1"
  shift
  case "$type" in
    success|error|warning|info|muted) _shui_message_simple "$type" "$@" ;;
    *) echo "shui: unknown message type '${type}'" >&2; return 1 ;;
  esac
}

_shui_message_simple() {
  local type="$1" msg lines_before
  local -a reply
  shift
  _shui_positional "$@"
  msg="${reply[1]}" lines_before="${reply[2]:-0}"
  local icon color

  case "$type" in
    success) icon="$SHUI_ICON_SUCCESS" color="$SHUI_COLOR_SUCCESS" ;;
    error)   icon="$SHUI_ICON_ERROR"   color="$SHUI_COLOR_ERROR"   ;;
    warning) icon="$SHUI_ICON_WARNING" color="$SHUI_COLOR_WARNING" ;;
    info)    icon="$SHUI_ICON_INFO"    color="$SHUI_COLOR_INFO"    ;;
    muted)   icon=""                    color="$SHUI_COLOR_MUTED"   ;;
  esac

  # Diagnostics go to stderr, so `cmd | jq` or `x=$(cmd)` never swallows a
  # failure into data. Callers that already add >&2 are unaffected.
  if [[ "$type" == (error|warning) ]]; then
    _shui_message_emit "$type" "$color" "$icon" "$msg" "$lines_before" >&2
  else
    _shui_message_emit "$type" "$color" "$icon" "$msg" "$lines_before"
  fi
}

_shui_message_emit() {
  local type="$1" color="$2" icon="$3" msg="$4" lines_before="$5" i REPLY
  for ((i=0; i<lines_before; i++)); do echo; done
  if [[ "$type" == "muted" ]]; then
    # The indent a caller typed is the hanging indent: a muted line under a
    # heading keeps its margin on every line it wraps to.
    local margin="${msg%%[^ ]*}" line
    local -a reply
    _shui_cols_of 1
    _shui_wrap_hang $REPLY "$margin" "${msg#"$margin"}"
    for line in "${reply[@]}"; do echo -e - "${color}${line}${SHUI_RESET}"; done
  else
    _shui_message_lines "$color" "$icon" "$msg"
  fi
}
