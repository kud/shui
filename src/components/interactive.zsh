#!/usr/bin/env zsh

# Every prompt below reads its answer from /dev/tty, never stdin, so piped input
# cannot answer on the user's behalf. With no controlling terminal (cron, CI, a
# detached `setsid`, an agent's subprocess) that open fails: the read errors out,
# `confirm` falls back to its default and a `--default=y` reads as consent nobody
# gave, while `--default=n` exits 1 and the caller cannot tell "declined" from
# "never asked". Refuse instead: one stderr line and exit 2, before any prompt is
# drawn. The probe is a builtin redirect, so it costs no fork.
_shui_require_tty() {
  { true </dev/tty } 2>/dev/null && return 0
  printf 'shui: no terminal to ask; pass --yes\n' >&2
  return 2
}

_shui_confirm() {
  local default="n" REPLY MATCH MBEGIN MEND
  local prompt="Are you sure?"

  while [[ $# -gt 0 ]]; do
    case "$1" in
      --default=*) default="${1#--default=}"; shift ;;
      --)          shift; (( $# )) && prompt="${argv[-1]}"; break ;;
      *)           prompt="$1";              shift ;;
    esac
  done

  # Only a bare lowercase "y" counted as a yes default: "--default=Y" drew the
  # hint as y/N while enter answered yes, and "--default=yes" answered no.
  [[ "${(L)default}" == y* ]] && default=y || default=n

  _shui_require_tty || return 2

  local hint
  if [[ "$default" == "y" ]]; then
    hint="${SHUI_COLOR_ACCENT}Y${SHUI_RESET}/${SHUI_COLOR_MUTED}n${SHUI_RESET}"
  else
    hint="${SHUI_COLOR_MUTED}y${SHUI_RESET}/${SHUI_COLOR_ACCENT}N${SHUI_RESET}"
  fi

  _shui_icon_cell "$SHUI_COLOR_INFO" "$SHUI_ICON_INFO"
  printf '%s%s [%s] ' "$REPLY" "$prompt" "$hint" >&2

  local response
  read -r response </dev/tty
  response="${response:-$default}"

  [[ "$response" =~ ^[yY]$ ]]
}

_shui_select() {
  _shui_require_tty || return 2
  [[ "$1" == -- ]] && shift
  local prompt="$1"; shift
  local -a options=("$@")
  local opt REPLY MATCH MBEGIN MEND

  printf '%s%s%s\n' \
    "$SHUI_BOLD" "$prompt" "$SHUI_RESET" >&2

  local i=1
  for opt in "${options[@]}"; do
    printf '  %s%s)%s %s\n' "$SHUI_COLOR_MUTED" "$i" "$SHUI_RESET" "$opt" >&2
    (( i++ ))
  done

  _shui_icon_cell "$SHUI_COLOR_MUTED" "$SHUI_ICON_ARROW"
  printf '%s' "$REPLY" >&2

  local choice
  read -r choice </dev/tty

  if [[ "$choice" =~ ^[0-9]+$ ]] && (( choice >= 1 && choice <= ${#options[@]} )); then
    printf '%s\n' "${options[$choice]}"
    return 0
  else
    printf 'shui: invalid selection "%s"\n' "$choice" >&2
    return 1
  fi
}


# Reads one keypress from the terminal and names it: up, down, left, right,
# home, end, pgup, pgdn, backtab, esc, enter, or the character itself; "" for a
# sequence nothing here uses. An escape sequence is read to its final byte, so a
# four-byte key such as PgDn (\e[6~) never leaves a stray "~" behind to be taken
# for the next keypress. Fails only when the terminal is gone. Sets REPLY.
#
# --resize=<rows cols> also wakes on a resize: REPLY=resize when the window is
# no longer the size given (inline), or the screen redrew its frame (full
# screen), so a list can draw itself again at the new size.
_shui_read_key() {
  emulate -L zsh
  local c seq size=""
  local -i watch=0
  [[ "${1:-}" == --resize=* ]] && { watch=1; size="${1#--resize=}"; }
  if _shui_screen_active; then
    _shui_screen_wait_key $watch || return 1
    c="$REPLY"
    [[ "$c" == resize ]] && return 0
  elif (( watch )); then
    _shui_wait_key_resize "$size" || return 1
    c="$REPLY"
    [[ "$c" == resize ]] && return 0
  else
    IFS= read -rk1 c </dev/tty || return 1
  fi
  case "$c" in
    $'\r'|$'\n') REPLY=enter; return 0 ;;
    $'\033')     ;;
    *)           REPLY="$c"; return 0 ;;
  esac

  # A bare escape sends nothing after it; a slow link gets 0.4s to prove otherwise.
  if ! IFS= read -rk1 -t 0.4 c </dev/tty; then
    REPLY=esc
    return 0
  fi
  REPLY=""
  [[ "$c" == '[' || "$c" == 'O' ]] || return 0
  seq="$c"
  while (( ${#seq} < 8 )) && IFS= read -rk1 -t 0.4 c </dev/tty; do
    seq+="$c"
    [[ "$seq" != '[[' && "$c" == [@-~] ]] && break
  done
  case "$seq" in
    '[A'|'OA')             REPLY=up ;;
    '[B'|'OB')             REPLY=down ;;
    '[C'|'OC')             REPLY=right ;;
    '[D'|'OD')             REPLY=left ;;
    '[H'|'OH'|'[1~'|'[7~') REPLY=home ;;
    '[F'|'OF'|'[4~'|'[8~') REPLY=end ;;
    '[5~')                 REPLY=pgup ;;
    '[6~')                 REPLY=pgdn ;;
    '[Z')                  REPLY=backtab ;;
  esac
  return 0
}

# One raw byte from the terminal, or REPLY=resize once `stty size` is no longer
# $1. A read that gives up long before its timeout found the terminal closed: 1.
_shui_wait_key_resize() {
  emulate -L zsh
  zmodload zsh/datetime 2>/dev/null
  local c size
  local -F started
  while true; do
    started=$EPOCHREALTIME
    if IFS= read -rk1 -t 0.15 c </dev/tty; then
      REPLY="$c"
      return 0
    fi
    (( EPOCHREALTIME - started < 0.05 )) && return 1
    { size=$(stty size </dev/tty) } 2>/dev/null
    if [[ -n "$size" && "$size" != "$1" ]]; then
      REPLY=resize
      return 0
    fi
  done
}

# Which slice of a list to draw. A list taller than the terminal cannot be
# redrawn by moving the cursor up its full height: the cursor stops at the top
# row, and every redraw lands below the last one. So a long list shows a window,
# scrolled just far enough to keep the cursor in it, and a position line under it.
#
#   $1 options  $2 cursor  $3 current top  $4 rows free for the list
#
# Sets reply=(top height marker), marker 1 when the list is clipped and the
# position line fits. Pure, so the arithmetic is testable without a terminal.
_shui_list_window() {
  emulate -L zsh
  local -i n=$1 cursor=$2 top=$3 avail=$4 height marker=1
  if (( n <= avail )); then
    reply=(1 $n 0)
    return
  fi
  height=$(( avail - 1 ))
  if (( height < 1 )); then
    height=$(( avail > 1 ? avail : 1 ))
    marker=0
  fi
  (( cursor < 1 )) && cursor=1
  (( top > cursor )) && top=$cursor
  (( cursor > top + height - 1 )) && top=$(( cursor - height + 1 ))
  (( top > n - height + 1 )) && top=$(( n - height + 1 ))
  (( top < 1 )) && top=1
  reply=($top $height $marker)
}

# The state glyphs a list draws: pointer, ticked, unticked. Ticks are ● and ○
# (spec v0.5.0, system.md Focus), never boxes. A tick
# and a cursor are state, not decoration, so an icon set that blanks them
# (`none`) must not blank the state: each empty token falls back to ASCII, and
# the two ticks are padded to one width so a tick never shifts its row.
# Sets reply=(pointer ticked unticked).
_shui_list_glyphs() {
  emulate -L zsh
  local pointer="${SHUI_ICON_POINTER:->}"
  local on="${SHUI_ICON_CIRCLE:-[x]}" off="${SHUI_ICON_CIRCLE_EMPTY:-[ ]}"
  local -i gap=$(( ${(m)#on} - ${(m)#off} ))
  local _sp=""
  if (( gap > 0 )); then
    off+="${(l:gap:)_sp}"
  elif (( gap < 0 )); then
    on+="${(l:-gap:)_sp}"
  fi
  reply=("$pointer" "$on" "$off")
}

# One frame of a radio or multiselect list, drawn over the previous one. Reads
# the caller's locals: mode (radio|multi), labels and descs (display text),
# label_w, max_len, n, cursor, selected, header_w; updates top, page and drawn
# (the visible width of each line written, which the next frame climbs back over).
#
# Every line is cut to the terminal's width, hint first and then label, so no
# line wraps and the climb is exact. Only the display is cut: callers still get
# the full label back.
_shui_list_render() {
  local -a reply
  local REPLY
  _shui_tty_size
  local -i rows=${reply[1]} cols=${reply[2]}
  local -i limit=$(( cols - 1 ))
  local -i header_rows=$(( header_w > 0 ? (header_w + cols - 1) / cols : 1 ))
  local -i avail=$(( rows - 1 - header_rows ))
  (( avail < 2 )) && avail=$(( rows - 1 ))

  _shui_list_window $n $cursor $top $avail
  top=${reply[1]}
  local -i height=${reply[2]} marker=${reply[3]}
  page=$height

  local -i climbed=0
  if (( ${#drawn} )); then
    _shui_rows_drawn $cols "${drawn[@]}"
    climbed=$REPLY
    printf '\033[%dA' "$climbed"
  fi
  drawn=()

  local pointer on off _blank_src=""
  _shui_list_glyphs
  pointer=$reply[1] on=$reply[2] off=$reply[3]
  local blank="${(l:${(m)#pointer}:)_blank_src}" check
  local -i glyph_w=${(m)#pointer}
  # Multi mode marks the cursor with the same pointer column as radio: colour
  # alone disappears under `plain` and fails anyone who cannot tell the hues
  # apart. So a multi row is "  ❯ ● label", the pointer blank off the cursor.
  if [[ "$mode" == multi ]]; then
    glyph_w=$(( ${(m)#pointer} + 1 + ${(m)#on} ))
  fi
  local -i room=$(( limit - 3 - glyph_w ))
  local -i col=$(( max_len < room ? max_len : room ))
  (( col < 0 )) && col=0
  local -i i pad width hint_room
  local label desc

  for (( i = top; i < top + height; i++ )); do
    label="${labels[$i]}"
    desc="${descs[$i]}"
    (( label_w[$i] > col )) && { _shui_fit "$label" $col; label="$REPLY"; }
    hint_room=$(( room - col - 2 ))
    if [[ -n "$desc" ]]; then
      if (( hint_room >= 2 )); then
        _shui_fit "$desc" $hint_room
        desc="$REPLY"
      else
        desc=""
      fi
    fi
    pad=$(( col - ${(m)#label} + 2 ))
    width=$(( 3 + glyph_w + ${(m)#label} + pad + ${(m)#desc} ))
    (( width > limit )) && { (( pad -= width - limit )); width=$limit; }
    (( pad < 0 )) && pad=0

    printf '\033[2K\r'
    if [[ "$mode" == radio ]]; then
      if (( i == cursor )); then
        printf '  %s%s%s %s%s%s%*s' \
          "$SHUI_COLOR_ACCENT" "$pointer" "$SHUI_RESET" \
          "$SHUI_COLOR_ACCENT" "$label" "$SHUI_RESET" \
          "$pad" ""
      else
        printf '  %s %s%*s' \
          "$blank" "$label" "$pad" ""
      fi
    else
      if (( selected[$i] )); then
        check="${SHUI_COLOR_SUCCESS}${on}${SHUI_RESET}"
      else
        check="${SHUI_COLOR_MUTED}${off}${SHUI_RESET}"
      fi
      # Bold, not PRIMARY, for the label: the default theme's PRIMARY is a
      # 256-colour code, and the pointer already says which row this is.
      if (( i == cursor )); then
        printf '  %s%s%s %s %s%s%s%*s' \
          "$SHUI_COLOR_ACCENT" "$pointer" "$SHUI_RESET" \
          "$check" "$SHUI_BOLD" "$label" "$SHUI_RESET" "$pad" ""
      else
        printf '  %s %s %s%*s' "$blank" "$check" "$label" "$pad" ""
      fi
    fi
    [[ -n "$desc" ]] && printf '%s%s%s' "$SHUI_COLOR_SECONDARY" "$desc" "$SHUI_RESET"
    printf '\n'
    drawn+=($width)
  done

  if (( marker )); then
    local position="$top–$(( top + height - 1 )) of $n"
    if [[ "$mode" == multi ]]; then
      local -i ticked=0
      for (( i = 1; i <= n; i++ )); do (( selected[$i] )) && (( ticked++ )); done
      (( ticked )) && position+=" · $ticked selected"
    fi
    _shui_fit "$position" $(( limit - 2 ))
    printf '\033[2K\r  %s%s%s\n' "$SHUI_COLOR_MUTED" "$REPLY" "$SHUI_RESET"
    drawn+=($(( 2 + ${(m)#REPLY} )))
  fi

  # A frame shorter than the last one (the window shrank, the list stopped being
  # clipped) leaves the old frame's tail below it.
  (( ${#drawn} < climbed )) && _shui_erase_below
  return 0
}

# The shared loop behind radio and multiselect: draws, reads keys, redraws, and
# hands back the tty as it found it. Sets the caller's cursor and selected.
# Returns 0 on enter, 130 on q, esc or ctrl-c, 2 if the terminal goes away.
#
# $2 names another renderer (the column one), whose caller has already drawn
# the lines above the list; without it, the label⇥hint list is set up here.
# A caller's on_tick, when set, names a function to run whenever the ticked set
# changes, before the redraw.
_shui_list_run() {
  local hint="$1" render="${2:-_shui_list_render}"
  local -a labels descs label_w drawn
  local -i max_len=0 top=1 page=1 header_w i
  local opt REPLY

  [[ "$render" == _shui_list_render ]] && for opt in "${options[@]}"; do
    _shui_plain "${opt%%$'\t'*}"
    labels+=("$REPLY")
    label_w+=(${(m)#REPLY})
    (( ${(m)#REPLY} > max_len )) && max_len=${(m)#REPLY}
    if [[ "$opt" == *$'\t'* ]]; then
      _shui_plain "${opt#*$'\t'}"
      descs+=("$REPLY")
    else
      descs+=("")
    fi
  done

  if [[ "$render" == _shui_list_render ]]; then
    _shui_plain "$prompt"
    header_w=$(( ${(m)#REPLY} + 1 + ${(m)#hint} ))
    printf '%s%s%s %s%s%s\n' \
      "$SHUI_BOLD" "$prompt" "$SHUI_RESET" \
      "$SHUI_COLOR_MUTED" "$hint" "$SHUI_RESET" >&2
  fi
  $render >&2

  # stdin on the tty, stdout on /dev/null, here and at every other stty call in
  # this file. macOS stty writes "stdout appears redirected, but stdin is the
  # control descriptor" to stderr when stdout is /dev/tty, and it writes the same
  # line when stdout is a caller's pipe ("ambre install | tee log"). That line
  # lands between the first draw and the first redraw, so every redraw starts one
  # row low and the top option shows up twice. /dev/null is the only target that
  # avoids the warning in both cases.
  #
  # -isig makes ctrl-c a keypress like q. As a signal it killed the caller's
  # script mid-prompt, past the restore below: echo off, cursor hidden.
  local old_stty
  local -i exit_code=0
  old_stty=$(stty -g </dev/tty 2>/dev/null) || old_stty=""
  [[ -n "$old_stty" ]] && stty -echo -icanon -isig min 1 time 0 </dev/tty >/dev/null
  _shui_cursor hide-cursor >&2

  # The terminal goes back in `always`, so an error inside the loop (a bad
  # redraw, a caller's function gone wrong) still hands back echo and cursor.
  {
    while true; do
      if ! _shui_read_key; then
        exit_code=2
        break
      fi
      case "$REPLY" in
        up|k)   (( cursor > 1 )) && (( cursor-- )) ;;
        down|j) (( cursor < n )) && (( cursor++ )) ;;
        home|g) cursor=1 ;;
        end|G)  cursor=$n ;;
        pgup)   cursor=$(( cursor - page > 1 ? cursor - page : 1 )) ;;
        pgdn)   cursor=$(( cursor + page < n ? cursor + page : n )) ;;
        ' ')
          if [[ "$mode" == multi ]] && (( n )); then
            selected[$cursor]=$(( ! selected[$cursor] ))
            [[ -n "${on_tick:-}" ]] && $on_tick
          fi
          ;;
        a|A)
          if [[ "$mode" == multi ]]; then
            local -i all=1
            for (( i = 1; i <= n; i++ )); do (( selected[$i] )) || { all=0; break; }; done
            for (( i = 1; i <= n; i++ )); do selected[$i]=$(( all ? 0 : 1 )); done
            [[ -n "${on_tick:-}" ]] && $on_tick
          fi
          ;;
        enter) break ;;
        esc|q|Q|$'\003') exit_code=130; break ;;
      esac
      $render >&2
    done
  } always {
    [[ -n "$old_stty" ]] && stty "$old_stty" </dev/tty >/dev/null
    _shui_cursor show-cursor >&2
    printf '\n' >&2
  }
  return $exit_code
}

_shui_radio() {
  emulate -L zsh
  [[ "$1" == -- ]] && shift
  local prompt="$1"; shift
  local -a options=("$@")
  local -i n=${#options[@]} cursor=1 exit_code
  # Nothing to choose from is not a choice: exiting 0 would hand back an empty
  # "selection" as though someone had made it. Same answer as tabs.
  (( n == 0 )) && return 1
  _shui_require_tty || return 2
  local mode=radio
  local -a selected

  _shui_list_run "↑↓/jk move · g/G first/last · enter select · q cancel"
  exit_code=$?

  (( exit_code == 0 )) && printf '%s\n' "${options[$cursor]%%$'\t'*}"
  return $exit_code
}

# shui multiselect [--columns=<spec>] [--header=<row>] [--keys=<text>]
#                  [--details=<array>] [--footer=<function>] <prompt> <row>…
#
# Flags are read only before the prompt, only in these five exact forms, and
# stop at "--" or the first other argument, so a prompt that merely starts with
# "--" is still a prompt. A bad flag is the caller's mistake, reported on stderr
# with exit 1, before the terminal is touched; 2 stays "no terminal".
#
# Every local here is _shui_-prefixed until the --details array has been copied:
# ${(P)name} resolves through dynamic scope, so a caller array called "labels"
# or "selected" would otherwise read shui's own local of that name.
_shui_multiselect() {
  emulate -L zsh
  local _shui_columns="" _shui_header="" _shui_keys="" _shui_details_name="" _shui_footer=""
  local _shui_groups_name="" _shui_bind="" _shui_detail_fn="" _shui_detail_h="" _shui_selected_name=""
  local _shui_resume="" _shui_state="" _shui_e REPLY MATCH MBEGIN MEND
  local -i _shui_has_columns=0 _shui_has_details=0 _shui_has_keys=0 _shui_picker_on=0
  local -a _shui_details _shui_spec _shui_groups _shui_selected_ids reply

  while (( $# )); do
    case "$1" in
      --columns=*) _shui_columns="${1#--columns=}"; _shui_has_columns=1 ;;
      --header=*)  _shui_header="${1#--header=}" ;;
      --keys=*)    _shui_keys="${1#--keys=}"; _shui_has_keys=1 ;;
      --groups=*)  _shui_groups_name="${1#--groups=}"; _shui_picker_on=1 ;;
      --bind=*)    _shui_bind="${1#--bind=}"; _shui_picker_on=1 ;;
      --detail=*)  _shui_detail_fn="${1#--detail=}"; _shui_picker_on=1 ;;
      --detail-height=*) _shui_detail_h="${1#--detail-height=}"; _shui_picker_on=1 ;;
      --selected=*) _shui_selected_name="${1#--selected=}"; _shui_picker_on=1 ;;
      --resume=*)  _shui_resume="${1#--resume=}"; _shui_picker_on=1 ;;
      --details=*) _shui_details_name="${1#--details=}"; _shui_has_details=1 ;;
      --footer=*)  _shui_footer="${1#--footer=}" ;;
      --)          shift; break ;;
      *)           break ;;
    esac
    shift
  done

  if (( _shui_has_columns )) && ! _shui_columns_parse "$_shui_columns"; then
    printf 'shui: multiselect: %s\n' "$REPLY" >&2
    return 1
  fi
  if (( ! _shui_has_columns )) && [[ -n "$_shui_header$_shui_details_name$_shui_footer" ]]; then
    printf 'shui: multiselect: --header, --details and --footer need --columns\n' >&2
    return 1
  fi
  if (( ! _shui_has_columns && _shui_picker_on )); then
    printf 'shui: multiselect: --groups, --bind, --detail, --selected and --resume need --columns\n' >&2
    return 1
  fi
  if [[ -n "$_shui_groups_name" ]]; then
    _shui_multiselect_array --groups "$_shui_groups_name" $(( $# > 0 ? $# - 1 : 0 )) || return 1
    _shui_groups=("${(@P)_shui_groups_name}")
    for _shui_e in "${_shui_groups[@]}"; do
      if [[ "$_shui_e" != (open|collapsed|done):* ]]; then
        printf 'shui: multiselect: --groups: %s is not open:, collapsed: or done: and a title\n' "${(q+)_shui_e}" >&2
        return 1
      fi
    done
  fi
  if [[ -n "$_shui_selected_name" ]]; then
    _shui_multiselect_array --selected "$_shui_selected_name" || return 1
    _shui_selected_ids=("${(@P)_shui_selected_name}")
  fi
  if [[ -n "$_shui_detail_fn" ]] && (( ! $+functions[$_shui_detail_fn] )); then
    printf 'shui: multiselect: --detail: no function named %s\n' "${(q+)_shui_detail_fn}" >&2
    return 1
  fi
  if [[ -n "$_shui_detail_h" && "$_shui_detail_h" != <1-> ]]; then
    printf 'shui: multiselect: --detail-height: %s is not a positive number\n' "${(q+)_shui_detail_h}" >&2
    return 1
  fi
  if (( _shui_has_details )); then
    if [[ ! "$_shui_details_name" =~ '^[A-Za-z_][A-Za-z0-9_]*$' ]]; then
      printf 'shui: multiselect: --details: %s is not a variable name\n' "${(q+)_shui_details_name}" >&2
      return 1
    fi
    if [[ "${(Pt)_shui_details_name}" != array* ]]; then
      printf 'shui: multiselect: --details: %s is not an array\n' "$_shui_details_name" >&2
      return 1
    fi
    _shui_details=("${(@P)_shui_details_name}")
    if (( ${#_shui_details} != $# - 1 )); then
      printf 'shui: multiselect: --details: %s has %d elements for %d rows\n' \
        "$_shui_details_name" ${#_shui_details} $(( $# > 0 ? $# - 1 : 0 )) >&2
      return 1
    fi
  fi
  if [[ -n "$_shui_footer" ]] && (( ! $+functions[$_shui_footer] )); then
    printf 'shui: multiselect: --footer: no function named %s\n' "${(q+)_shui_footer}" >&2
    return 1
  fi

  _shui_require_tty || return 2
  local prompt="$1"; shift
  local -a options=("$@")
  local -i n=${#options[@]} cursor=1 exit_code i
  local mode=multi
  local -a selected
  for (( i = 1; i <= n; i++ )); do selected[$i]=0; done

  local keys="${_shui_keys:-↑↓/jk move · space toggle · a all · enter confirm · q cancel}"

  if (( _shui_picker_on )); then
    (( _shui_has_keys )) || [[ -z "$_shui_groups_name" ]] ||
      keys="↑↓ move · space toggle · a all in group · tab more · enter confirm · q cancel"
    _shui_picker
    exit_code=$?
  elif (( ! _shui_has_columns )); then
    # "label<TAB>hint", as in radio: the hint is drawn as an aligned grey column and
    # never returned, so a caller gets back only the labels it can act on.
    _shui_list_run "$keys"
    exit_code=$?
  else
    _shui_multiselect_columns
    exit_code=$?
  fi

  # A --bind key: the state line first, then the ticked ids.
  if (( exit_code == 3 )); then
    printf '%s\n' "$_shui_state"
  fi
  if (( exit_code == 0 || exit_code == 3 )); then
    for (( i = 1; i <= n; i++ )); do
      (( selected[$i] )) && printf '%s\n' "${options[$i]%%$'\t'*}"
    done
  fi
  return $exit_code
}

# _shui_multiselect_array <flag> <name> [<rows>]: <name> must name an array, of
# <rows> elements when given. Reports on stderr and returns 1 otherwise.
_shui_multiselect_array() {
  if [[ ! "$2" =~ '^[A-Za-z_][A-Za-z0-9_]*$' ]]; then
    printf 'shui: multiselect: %s: %s is not a variable name\n' "$1" "${(q+)2}" >&2
    return 1
  fi
  if [[ "${(Pt)2}" != array* ]]; then
    printf 'shui: multiselect: %s: %s is not an array\n' "$1" "$2" >&2
    return 1
  fi
  if [[ -n "${3:-}" ]] && (( ${#${(@P)2}} != $3 )); then
    printf 'shui: multiselect: %s: %s has %d elements for %d rows\n' "$1" "$2" ${#${(@P)2}} $3 >&2
    return 1
  fi
}

# The column path of multiselect: rows are "id⇥cell⇥cell…", the id is never
# drawn. Reads _shui_multiselect's locals; draws the prompt and key lines once,
# then hands the loop the column renderer.
_shui_multiselect_columns() {
  local col_spec_text="$_shui_columns" col_header="$_shui_header" col_footer=""
  local -a col_rows col_details cells
  local -i col_pane_h=0 col_head_rows=3 col_has_footer=0 col_flex_natural=0 k flex_at=0
  local opt on_tick="" REPLY
  local -a reply

  # The flexible column takes what is left, but no more than its widest cell:
  # a short name followed by fifty columns of nothing reads as two lists. All
  # rows are measured once, so the width holds while the list scrolls.
  _shui_columns_parse "$col_spec_text"
  for (( k = 1; k <= ${#reply}; k++ )); do
    [[ "${reply[k]}" == ?' 0 '* ]] && flex_at=$k
  done
  for opt in "${options[@]}" $'\t'"$col_header"; do
    if [[ "$opt" == *$'\t'* ]]; then
      col_rows+=("${opt#*$'\t'}")
    else
      col_rows+=("")
    fi
    if (( flex_at )); then
      cells=("${(@ps:\t:)col_rows[-1]}")
      _shui_markup "${cells[flex_at]:-}"
      (( reply[2] > col_flex_natural )) && col_flex_natural=${reply[2]}
    fi
  done
  col_rows[-1]=()

  if (( _shui_has_details )); then
    col_details=("${_shui_details[@]}")
    for opt in "${col_details[@]}"; do
      k=${#${(@f)opt}}
      (( k > col_pane_h )) && col_pane_h=$k
    done
    (( col_pane_h > _SHUI_PANE_MAX )) && col_pane_h=$_SHUI_PANE_MAX
  fi

  if [[ -n "$_shui_footer" ]]; then
    col_has_footer=1
    on_tick=_shui_multiselect_footer
    _shui_multiselect_footer
  fi

  _shui_tty_size
  local -i limit=$(( reply[2] - 1 ))
  _shui_plain "$prompt"
  _shui_fit "$REPLY" $limit
  printf '%s%s%s\n' "$SHUI_BOLD" "$REPLY" "$SHUI_RESET" >&2
  _shui_fit "$keys" $limit
  printf '%s%s%s\n\n' "$SHUI_COLOR_MUTED" "$REPLY" "$SHUI_RESET" >&2

  _shui_list_run "$keys" _shui_list_render_columns
}

# Runs the caller's --footer function on the ticked ids, in a subshell: it can
# neither change the picker's state nor print into the ids a caller captures.
# Its first line of output is the footer; a failure or no output is no footer.
_shui_multiselect_footer() {
  local -a ids
  local -i k
  for (( k = 1; k <= n; k++ )); do
    (( selected[$k] )) && ids+=("${options[$k]%%$'\t'*}")
  done
  col_footer=$("$_shui_footer" "${ids[@]}" </dev/null 2>/dev/null) || col_footer=""
  col_footer="${col_footer%%$'\n'*}"
}


# Pure validator — no TTY, no side effects. Returns 0 if $2 satisfies rule $1.
# Named rules (email/url/number) plus an arbitrary-regex fallback, so it stays
# unit-testable in isolation while _shui_input owns the prompt/retry loop.
_shui_validate_value() {
  local rule="$1" value="$2" MATCH MBEGIN MEND
  case "$rule" in
    email)  [[ "$value" =~ '^[^[:space:]@]+@[^[:space:]@]+\.[^[:space:]@]+$' ]] ;;
    url)    [[ "$value" =~ '^https?://[^[:space:]]+$' ]] ;;
    number) [[ "$value" =~ '^-?[0-9]+$' ]] ;;
    *)      [[ "$value" =~ "$rule" ]] ;;
  esac
}

_shui_input() {
  local default=""
  local prompt="Input:"
  local validate=""

  while [[ $# -gt 0 ]]; do
    case "$1" in
      --default=*)  default="${1#--default=}";   shift ;;
      --validate=*) validate="${1#--validate=}"; shift ;;
      --)           shift; (( $# )) && prompt="${argv[-1]}"; break ;;
      *)            prompt="$1";                  shift ;;
    esac
  done

  _shui_require_tty || return 2

  local hint=""
  [[ -n "$default" ]] && hint=" ${SHUI_COLOR_MUTED}(${default})${SHUI_RESET}"

  local value
  while true; do
    printf '%s%s%s%s ' \
      "$SHUI_BOLD" "$prompt" "$SHUI_RESET" "$hint" >&2

    read -r value </dev/tty
    value="${value:-$default}"

    if [[ -n "$validate" ]] && ! _shui_validate_value "$validate" "$value"; then
      _shui_icon_cell "$SHUI_COLOR_ERROR" "$SHUI_ICON_ERROR"
      printf '%sInvalid input — expected %s%s%s\n' \
        "$REPLY" "$SHUI_COLOR_MUTED" "$validate" "$SHUI_RESET" >&2
      continue
    fi
    break
  done

  printf '%s\n' "$value"
}

# The muted hint after the password prompt, standing in for the stars.
typeset -g _SHUI_PASSWORD_HINT="typing hidden"

# Hidden text entry. Nothing typed is echoed; the value prints to stdout,
# matching _shui_input.
#
# By default it is a plain line read with echo off and the line discipline left
# canonical: the shape of sudo's prompt, which is what a terminal watches for
# before turning on secure keyboard entry (iTerm2's padlock, Terminal.app's
# Secure Keyboard Entry). Raw mode, which a '*' per keystroke needs, hides the
# prompt from that check, so --mask trades secure entry for the stars.
_shui_password() {
  local prompt="Password:"
  local -i mask=0

  while [[ $# -gt 0 ]]; do
    case "$1" in
      --mask) mask=1;      shift ;;
      --)     shift; (( $# )) && prompt="${argv[-1]}"; break ;;
      *)      prompt="$1"; shift ;;
    esac
  done

  _shui_require_tty || return 2

  if (( mask )); then
    printf '%s%s%s ' "$SHUI_BOLD" "$prompt" "$SHUI_RESET" >&2
    _shui_password_masked
    return
  fi

  # Nothing moves while typing, so a muted hint, drawn like _shui_input's
  # default, says the keys are landing. The line is never rewritten afterwards.
  printf '%s%s%s %s(%s)%s ' "$SHUI_BOLD" "$prompt" "$SHUI_RESET" \
    "$SHUI_COLOR_MUTED" "$_SHUI_PASSWORD_HINT" "$SHUI_RESET" >&2

  setopt localoptions localtraps
  local old_stty value=""
  local -i exit_code=0
  old_stty=$(stty -g </dev/tty 2>/dev/null) || old_stty=""

  # Ctrl-C stays a signal here: isig must be on for the terminal to see a
  # password prompt. Untrapped it killed the prompt with echo still off. The
  # trap's break ends the one-pass loop, which is what stops read: zsh retries
  # a read a plain trap interrupted. localtraps drops the trap on return.
  trap 'exit_code=130; break' INT
  stty -echo icanon isig </dev/tty >/dev/null 2>&1
  while true; do
    read -r value </dev/tty || (( exit_code )) || exit_code=2
    break
  done
  stty "${old_stty:-echo}" </dev/tty >/dev/null 2>&1
  printf '\n' >&2

  (( exit_code )) && return $exit_code
  printf '%s\n' "$value"
}

# --mask: echoes '*' per keystroke. Reads raw, so secure keyboard entry never
# engages. Runs inside _shui_password, after the prompt is drawn.
_shui_password_masked() {
  # -isig makes ctrl-c a keypress: as a signal it killed the caller with echo
  # still off, and the cancel branch below never ran.
  local old_stty value=""
  local -i exit_code=0
  old_stty=$(stty -g </dev/tty 2>/dev/null) || old_stty=""
  [[ -n "$old_stty" ]] && stty -echo -icanon -isig min 1 time 0 </dev/tty >/dev/null

  # Keys arrive whole (_shui_read_key): arrows, Home, Delete and the like used to
  # be swallowed two bytes at a time, so the "~" ending Delete or PgUp went into
  # the password unseen.
  while true; do
    if ! _shui_read_key; then
      exit_code=2
      break
    fi
    case "$REPLY" in
      enter)   break ;;
      $'\003') exit_code=130; break ;;            # ctrl-c — cancel
      $'\177'|$'\010')                            # backspace / delete
        if (( ${#value} > 0 )); then
          value="${value[1,-2]}"
          printf '\b \b' >&2
        fi
        ;;
      [[:cntrl:]]) ;;                             # ignore other control chars
      ?) value+="$REPLY"; printf '*' >&2 ;;
      *) ;;                                       # a named key: arrows, home…
    esac
  done

  [[ -n "$old_stty" ]] && stty "$old_stty" </dev/tty >/dev/null
  printf '\n' >&2
  (( exit_code == 0 )) && printf '%s\n' "$value"
  return $exit_code
}
