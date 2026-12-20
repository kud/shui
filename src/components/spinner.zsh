#!/usr/bin/env zsh

_shui_spinner() {
  # Without these, an interactive shell's job control announced the background
  # command around the spinner: "[1] 12345" before it, "[1] + done" after.
  setopt local_options no_monitor no_notify

  local message="Loading…"
  local success_msg="" fail_msg=""

  while [[ "$1" != "--" && $# -gt 0 ]]; do
    case "$1" in
      --success=*) success_msg="${1#--success=}"; shift ;;
      --fail=*)    fail_msg="${1#--fail=}";       shift ;;
      *)           message="$1";                  shift ;;
    esac
  done
  [[ "$1" == "--" ]] && shift

  local -a frames=("${SHUI_SPEC_SPINNER_FRAMES[@]}")
  local interval
  printf -v interval '%.3f' $(( SHUI_SPEC_SPINNER_INTERVAL_MS / 1000.0 ))

  # Each frame returns to column 0 with \r, which only reaches the start of the
  # current row: a message wider than the terminal wraps, and every frame then
  # lands a row lower. The frames show it cut to fit; the final line is whole.
  local frame_msg="$message" REPLY
  local -a reply
  if [[ -t 1 ]]; then
    _shui_tty_size
    _shui_plain "$message"
    _shui_fit "$REPLY" $(( reply[2] - 3 ))
    frame_msg="$REPLY"
  fi

  _shui_iterm_progress 3
  "$@" &
  local pid=$!
  local i=1

  # Without motion the command runs unseen and only its final line is drawn.
  while _shui_motion && kill -0 "$pid" 2>/dev/null; do
    printf '\r%s%s%s %s' "$SHUI_COLOR_ACCENT" "${frames[$i]}" "$SHUI_RESET" "$frame_msg"
    i=$(( (i % ${#frames[@]}) + 1 ))
    sleep $interval
  done

  wait "$pid"
  local exit_code=$?

  printf '\r\033[K'

  if [[ $exit_code -eq 0 ]]; then
    _shui_iterm_progress 1 100
    _shui_icon_cell "$SHUI_COLOR_SUCCESS" "$SHUI_ICON_SUCCESS"
    echo -e "${REPLY}${success_msg:-${message}}"
  else
    _shui_iterm_progress 2
    _shui_icon_cell "$SHUI_COLOR_ERROR" "$SHUI_ICON_ERROR"
    echo -e "${REPLY}${fail_msg:-${message} failed}"
  fi

  _shui_iterm_progress 0
  return $exit_code
}

_shui_spinner_tick() {
  local frame_idx="$1" msg="$2"
  local -a frames=("${SHUI_SPEC_SPINNER_FRAMES[@]}")
  local idx=$(( (frame_idx % ${#frames[@]}) + 1 ))
  printf '\r%s%s%s %s' "$SHUI_COLOR_ACCENT" "${frames[$idx]}" "$SHUI_RESET" "$msg"
}

_shui_spinner_clear() {
  printf '\r\033[K'
}
