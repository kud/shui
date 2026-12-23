#!/usr/bin/env zsh
#
# The grouped picker: `shui multiselect --columns=…` with any of --groups,
# --bind, --detail, --selected or --resume. The flags are checked in
# interactive.zsh (_shui_multiselect); this file holds the model, the frame and
# the key loop. A column list with none of them still goes through
# _shui_list_render_columns, unchanged.
#
# The frame, top to bottom: the prompt with the ticked count, the key hint,
# the column header, the list area, the detail pane, the footer. The list area
# keeps one height for the whole run (the body's, inside `shui screen`; the
# longest the list can get, inline), so the pane below it never moves while the
# list scrolls or a group opens.
#
# Lines of the list, in `lines`:
#   "H k"  the header of group k, open: drawn, never a cursor stop
#   "C k"  group k, closed: one line, a cursor stop; tab opens it
#   "R i"  row i, a cursor stop; space ticks it
#
# Exit codes are multiselect's (0 enter, 130 cancel, 2 no terminal), plus 3 for
# a key named in --bind: _shui_picker_state then holds the line to pass back
# through --resume.

# Content lines of a --detail pane, the rule not counted.
typeset -gi _SHUI_PICKER_DETAIL_H=4

# The groups, from the caller's per-row --groups elements: consecutive rows
# with the same element are one group. Without --groups, one "plain" group with
# no header. Sets the caller's g_mode, g_title, g_first, g_last, g_open and
# row_group.
_shui_picker_groups() {
  local e prev=""
  local -i i k=0
  for (( i = 1; i <= n; i++ )); do
    if (( ${#_shui_groups} )); then
      e="${_shui_groups[i]}"
    else
      e="plain:"
    fi
    if (( i == 1 )) || [[ "$e" != "$prev" ]]; then
      (( k++ ))
      pk_g_mode[k]="${e%%:*}"
      pk_g_title[k]="${e#*:}"
      pk_g_first[k]=$i
      case "${pk_g_mode[k]}" in
        open|plain) pk_g_open[k]=1 ;;
        *)          pk_g_open[k]=0 ;;
      esac
    fi
    pk_g_last[k]=$i
    pk_row_group[i]=$k
    prev="$e"
  done
}

# Rebuilds `lines` from the groups and which of them are open.
_shui_picker_lines() {
  local -i k i
  pk_lines=()
  for (( k = 1; k <= ${#pk_g_mode}; k++ )); do
    if [[ "${pk_g_mode[k]}" == plain ]]; then
      for (( i = pk_g_first[k]; i <= pk_g_last[k]; i++ )); do pk_lines+=("R $i"); done
    elif (( pk_g_open[k] )); then
      pk_lines+=("H $k")
      for (( i = pk_g_first[k]; i <= pk_g_last[k]; i++ )); do pk_lines+=("R $i"); done
    else
      pk_lines+=("C $k")
    fi
  done
}

# Puts the cursor on the line $1 ("R 4", "C 2"), or, when that line is not
# shown, on the first stop.
_shui_picker_goto() {
  pk_cur=${pk_lines[(ie)$1]}
  if (( pk_cur > ${#pk_lines} )); then
    pk_cur=0
    _shui_picker_move 1 1
  fi
}

# Moves the cursor $2 stops in direction $1 (1 down, -1 up), stopping at the
# last stop there is. Headers are stepped over.
_shui_picker_move() {
  local -i d=$1 steps=$2 j=$pk_cur k
  while (( steps > 0 )); do
    k=$(( j + d ))
    while (( k >= 1 && k <= ${#pk_lines} )) && [[ "${pk_lines[k]}" == H* ]]; do (( k += d )); done
    (( k < 1 || k > ${#pk_lines} )) && break
    j=$k
    (( steps-- ))
  done
  (( j < 1 )) && j=1
  pk_cur=$j
}

# The group the cursor is in. Sets REPLY.
_shui_picker_cursor_group() {
  local line="${pk_lines[pk_cur]}"
  if [[ "$line" == R* ]]; then
    REPLY=${pk_row_group[${line#R }]}
  else
    REPLY=${line#? }
  fi
}

# tab: opens or closes the cursor's group when it can close (collapsed, done);
# from a group that cannot, the first collapsed group, else the first done one.
_shui_picker_tab() {
  local REPLY line="${pk_lines[pk_cur]}" mode
  local -i k t=0
  _shui_picker_cursor_group
  k=$REPLY
  if [[ "${pk_g_mode[k]}" == (collapsed|done) ]]; then
    t=$k
  else
    for mode in collapsed done; do
      for (( k = 1; k <= ${#pk_g_mode}; k++ )); do
        [[ "${pk_g_mode[k]}" == $mode ]] && { t=$k; break 2; }
      done
    done
  fi
  (( t )) || return 0
  pk_g_open[t]=$(( ! pk_g_open[t] ))
  _shui_picker_lines
  if (( pk_g_open[t] )) && [[ "$line" == "C $t" ]]; then
    line="R ${pk_g_first[t]}"
  elif (( ! pk_g_open[t] )) && [[ "$line" == R* ]] && (( pk_row_group[${line#R }] == t )); then
    line="C $t"
  fi
  _shui_picker_goto "$line"
}

# a: ticks every row of the cursor's group, or unticks them when all are ticked.
_shui_picker_all() {
  local REPLY
  local -i k i all=1
  [[ "${pk_lines[pk_cur]}" == R* ]] || return 1
  _shui_picker_cursor_group
  k=$REPLY
  for (( i = pk_g_first[k]; i <= pk_g_last[k]; i++ )); do (( selected[i] )) || { all=0; break; }; done
  for (( i = pk_g_first[k]; i <= pk_g_last[k]; i++ )); do selected[i]=$(( ! all )); done
}

# The footer: the caller's function on the ticked ids, as in multiselect.
# Inside `shui screen` it goes in the screen's footer bar, as plain text.
_shui_picker_footer() {
  local -a reply
  local REPLY
  _shui_multiselect_footer
  if _shui_screen_active; then
    _shui_markup "$col_footer"
    _shui_plain "${reply[1]}"
    _shui_screen_frame --footer="$REPLY"
  fi
}

# The pane's lines for the cursor row: the --detail function's output, or the
# row's --details element. A closed group has an empty pane. The function runs
# only when the cursor lands on another line.
_shui_picker_pane() {
  local line="${pk_lines[pk_cur]}" out
  [[ "$line" == "$pk_pane_key" ]] && return 0
  pk_pane_key="$line"
  pk_pane=() pk_pane_title=""
  [[ "$line" == R* ]] || return 0
  local -i i=${line#R }
  if [[ -n "$_shui_detail_fn" ]]; then
    out=$("$_shui_detail_fn" "${options[i]%%$'\t'*}" </dev/null 2>/dev/null) || out=""
    pk_pane=("${(@f)out}")
  elif (( _shui_has_details )); then
    pk_pane=("${(@f)_shui_details[i]}")
    pk_pane_title="${pk_pane[1]}"
    pk_pane[1]=()
  fi
}

# The line handed back with exit 3: key, cursor (a row id, or #k for closed
# group k), the open groups, the window's top, tab-separated.
_shui_picker_state() {
  local key="$1" line="${pk_lines[pk_cur]}" at
  local -a opened
  local -i k
  case "$key" in
    $'\t') key=tab ;;
    ' ')   key=space ;;
  esac
  if [[ "$line" == R* ]]; then
    at="${options[${line#R }]%%$'\t'*}"
  else
    at="#${line#? }"
  fi
  for (( k = 1; k <= ${#pk_g_mode}; k++ )); do
    [[ "${pk_g_mode[k]}" == (collapsed|done) ]] && (( pk_g_open[k] )) && opened+=($k)
  done
  REPLY="${key}"$'\t'"${at}"$'\t'"${(j:,:)opened}"$'\t'"${top}"
}

# --resume: opens the groups the state names, then finds the cursor again, by
# id, so a row that moved still gets it.
_shui_picker_resume() {
  local -a f=("${(@ps:\t:)1}")
  local at="${f[2]:-}" k
  local -i i
  for k in ${(s:,:)f[3]:-}; do
    [[ "$k" == <1-> ]] && (( k <= ${#pk_g_mode} )) && [[ "${pk_g_mode[k]}" == (collapsed|done) ]] && pk_g_open[k]=1
  done
  [[ "${f[4]:-}" == <1-> ]] && top=${f[4]}
  _shui_picker_lines
  if [[ "$at" == \#<1-> ]]; then
    _shui_picker_goto "C ${at#\#}"
    return
  fi
  for (( i = 1; i <= n; i++ )); do
    if [[ "${options[i]%%$'\t'*}" == "$at" ]]; then
      if (( pk_g_open[pk_row_group[i]] )); then
        _shui_picker_goto "R $i"
      else
        _shui_picker_goto "C ${pk_row_group[i]}"
      fi
      return
    fi
  done
  _shui_picker_goto ""
}

# One frame. Inline it climbs back over the last one; inside `shui screen` it
# starts from the body's first row every time, so a resize can never leave it
# drawn where the last one was.
_shui_picker_render() {
  local -a reply col_spec col_show pane_line
  local REPLY _sp="" line check base flexbase title hint
  local -i col_flex
  _shui_tty_size
  local -i rows=${reply[1]} cols=${reply[2]}
  local -i limit=$(( cols - 1 )) screen=0
  _shui_screen_active && screen=1
  if (( ! screen )); then
    { pk_size=$(stty size </dev/tty) } 2>/dev/null
  fi

  _shui_list_glyphs
  local pointer=$reply[1] on=$reply[2] off=$reply[3]
  local blank="${(l:${(m)#pointer}:)_sp}"
  local -i prefix_w=$(( 2 + ${(m)#pointer} + 1 + ${(m)#on} + 1 ))

  _shui_columns_parse "$col_spec_text"
  col_spec=("${reply[@]}")
  _shui_columns_fit $(( limit - prefix_w )) "$col_spec_text"
  col_flex=${reply[1]}
  col_show=("${reply[@]:1}")
  (( ${col_flex_natural:-0} > 0 && col_flex > col_flex_natural )) && col_flex=$col_flex_natural

  local -i show_keys=$(( ! (screen && pk_has_footer) ))
  local -i head_rows=$(( 2 + show_keys ))
  local -i show_header=$(( ${#col_header} > 0 ))
  local -i pane_rows=$(( pk_detail_h > 0 ? pk_detail_h + 2 : 0 ))
  local -i foot_rows=$(( pk_has_footer && ! screen ? 2 : 0 ))
  local -i avail=$(( rows - 1 - head_rows - show_header - pane_rows - foot_rows ))
  if (( avail < 5 && pane_rows )); then
    (( avail += pane_rows ))
    pane_rows=0
  fi
  if (( avail < 3 && show_header )); then
    (( avail += 1 ))
    show_header=0
  fi
  (( avail < 1 )) && avail=1
  local -i area=$avail
  (( ! screen && pk_max_lines < area )) && area=$pk_max_lines

  _shui_list_window ${#pk_lines} $pk_cur $top $area
  top=${reply[1]}
  local -i height=${reply[2]} marker=${reply[3]}
  page=$height

  local -i climbed=0
  if (( screen )); then
    _shui_screen_home
  elif (( ${#drawn} )); then
    _shui_rows_drawn $cols "${drawn[@]}"
    climbed=$REPLY
    printf '\033[%dA' "$climbed"
  fi
  drawn=()

  local -i i k w ticked=0
  for (( i = 1; i <= n; i++ )); do (( selected[i] )) && (( ticked++ )); done

  # The prompt, and how many are ticked.
  _shui_plain "$prompt"
  local count="" head="$REPLY"
  (( ticked )) && count="$ticked selected"
  _shui_fit "$head" $limit
  head="$REPLY"
  w=$(( limit - ${(m)#head} - 3 ))
  if [[ -n "$count" ]] && (( w > 0 )); then
    _shui_fit "$count" $w
    count="$REPLY"
    printf '\033[2K\r%s%s%s   %s%s%s\n' "$SHUI_BOLD" "$head" "$SHUI_RESET" "$SHUI_COLOR_MUTED" "$count" "$SHUI_RESET"
    drawn+=($(( ${(m)#head} + 3 + ${(m)#count} )))
  else
    printf '\033[2K\r%s%s%s\n' "$SHUI_BOLD" "$head" "$SHUI_RESET"
    drawn+=(${(m)#head})
  fi
  if (( show_keys )); then
    _shui_fit "$keys" $limit
    printf '\033[2K\r%s%s%s\n' "$SHUI_COLOR_MUTED" "$REPLY" "$SHUI_RESET"
    drawn+=(${(m)#REPLY})
  fi
  printf '\033[2K\r\n'
  drawn+=(0)

  if (( show_header )); then
    _shui_columns_line "$col_header" "$SHUI_COLOR_MUTED" ""
    printf '\033[2K\r%*s%s\n' $prefix_w "" "${reply[1]}"
    drawn+=($(( prefix_w + reply[2] )))
  fi

  for (( i = top; i < top + height; i++ )); do
    line="${pk_lines[i]}"
    k=${line#? }
    case "$line" in
      R*)
        if (( selected[k] )); then
          check="${SHUI_COLOR_SUCCESS}${on}${SHUI_RESET}"
        else
          check="${SHUI_COLOR_MUTED}${off}${SHUI_RESET}"
        fi
        base=""
        [[ "${pk_g_mode[pk_row_group[k]]}" == done ]] && base="$SHUI_COLOR_MUTED"
        flexbase="$base"
        (( i == pk_cur )) && flexbase="$SHUI_BOLD"
        # Off the cursor a pill drops its fill: stacked fills merge into one slab.
        local -i _shui_pill_quiet=$(( i != pk_cur ))
        _shui_columns_line "${col_rows[k]}" "$base" "$flexbase"
        _shui_pill_quiet=0
        if (( i == pk_cur )); then
          printf '\033[2K\r  %s%s%s %s %s\n' "$SHUI_COLOR_ACCENT" "$pointer" "$SHUI_RESET" "$check" "${reply[1]}"
        else
          printf '\033[2K\r  %s %s %s\n' "$blank" "$check" "${reply[1]}"
        fi
        drawn+=($(( prefix_w + reply[2] )))
        ;;
      H*|C*)
        # "▲ Exposed 12", then a muted hint: how to open or close it, or, for
        # a closed done group, the ids it holds.
        title="${pk_g_title[k]} $(( pk_g_last[k] - pk_g_first[k] + 1 ))"
        hint=""
        if [[ "$line" == C* ]]; then
          if [[ "${pk_g_mode[k]}" == done ]]; then
            local -a names=()
            local -i r
            for (( r = pk_g_first[k]; r <= pk_g_last[k]; r++ )); do names+=("${options[r]%%$'\t'*}"); done
            hint="${(j: · :)names}"
          else
            hint="tab to show"
          fi
        elif [[ "${pk_g_mode[k]}" == (collapsed|done) ]]; then
          hint="tab to hide"
        fi
        base=""
        (( i == pk_cur )) && base="$SHUI_BOLD"
        _shui_markup "$title" $(( limit - 2 - ${(m)#pointer} - 1 )) "$base"
        local cell="${reply[1]}"
        w=$(( 2 + ${(m)#pointer} + 1 + reply[2] ))
        if [[ -n "$hint" ]] && (( limit - w - 2 > 1 )); then
          _shui_plain "$hint"
          _shui_fit "$REPLY" $(( limit - w - 2 ))
          hint="  ${SHUI_COLOR_MUTED}${REPLY}${SHUI_RESET}"
          (( w += 2 + ${(m)#REPLY} ))
        else
          hint=""
        fi
        if (( i == pk_cur )); then
          printf '\033[2K\r  %s%s%s %s%s\n' "$SHUI_COLOR_ACCENT" "$pointer" "$SHUI_RESET" "$cell" "$hint"
        else
          printf '\033[2K\r  %s %s%s\n' "$blank" "$cell" "$hint"
        fi
        drawn+=($w)
        ;;
    esac
  done

  if (( marker )); then
    local -i below=$(( ${#pk_lines} - top - height + 1 ))
    local position
    if (( below > 0 )); then
      position="… $below more ↓"
    else
      position="↑ $(( top - 1 )) more"
    fi
    _shui_fit "$position" $(( limit - 2 ))
    printf '\033[2K\r  %s %s%s%s\n' "$blank" "$SHUI_COLOR_MUTED" "$REPLY" "$SHUI_RESET"
    drawn+=($(( 3 + ${(m)#pointer} + ${(m)#REPLY} )))
  fi
  # The list area keeps its height, so the pane under it stays put.
  for (( i = height + marker; i < area; i++ )); do
    printf '\033[2K\r\n'
    drawn+=(0)
  done

  if (( pane_rows )); then
    _shui_picker_pane
    printf '\033[2K\r\n'
    drawn+=(0)
    local rule_char='─'
    [[ "${_SHUI_ICONS:-}" == ascii ]] && rule_char='-'
    _shui_markup "$pk_pane_title" $(( limit - 2 - 4 )) "$SHUI_COLOR_MUTED"
    if (( reply[2] )); then
      w=$(( limit - 2 - 4 - reply[2] ))
      (( w < 0 )) && w=0
      printf '\033[2K\r  %s%s%s %s%s %s%s\n' "$SHUI_COLOR_MUTED" "$rule_char$rule_char" "$SHUI_RESET" \
        "${reply[1]}" "$SHUI_COLOR_MUTED" "${(pl:w::$rule_char:)_sp}" "$SHUI_RESET"
    else
      printf '\033[2K\r  %s%s%s\n' "$SHUI_COLOR_MUTED" "${(pl:limit-2::$rule_char:)_sp}" "$SHUI_RESET"
    fi
    drawn+=($limit)
    for (( i = 1; i <= pk_detail_h; i++ )); do
      if (( i <= ${#pk_pane} )) && [[ -n "${pk_pane[i]}" ]]; then
        _shui_markup "${pk_pane[i]}" $(( limit - 2 )) ""
        printf '\033[2K\r  %s\n' "${reply[1]}"
        drawn+=($(( 2 + reply[2] )))
      else
        printf '\033[2K\r\n'
        drawn+=(0)
      fi
    done
  fi

  if (( foot_rows )); then
    printf '\033[2K\r\n'
    drawn+=(0)
    _shui_markup "$col_footer" $(( limit - 2 )) ""
    printf '\033[2K\r  %s\n' "${reply[1]}"
    drawn+=($(( 2 + reply[2] )))
  fi

  if (( screen )); then
    _shui_erase_below
  elif (( ${#drawn} < climbed )); then
    _shui_erase_below
  fi
  return 0
}

# The picker itself. Reads _shui_multiselect's locals (options, n, prompt,
# keys, selected and the _shui_* flags); sets selected, and _shui_state on
# exit 3.
_shui_picker() {
  local col_spec_text="$_shui_columns" col_header="$_shui_header" col_footer=""
  local pk_size="" pk_pane_key=$'\0' pk_pane_title="" opt key on_tick="" REPLY
  local -a col_rows cells reply drawn pk_lines pk_pane pk_binds
  local -a pk_g_mode pk_g_title pk_g_first pk_g_last pk_g_open pk_row_group
  local -i pk_cur=1 top=1 page=1 pk_max_lines=0 pk_has_footer=0 pk_detail_h=0
  local -i col_flex_natural=0 flex_at=0 k i exit_code=0

  # Cells, and the widest flexible cell, as the column list measures them.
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

  _shui_picker_groups
  for (( k = 1; k <= ${#pk_g_mode}; k++ )); do
    (( pk_max_lines += pk_g_last[k] - pk_g_first[k] + 1 ))
    [[ "${pk_g_mode[k]}" == plain ]] || (( pk_max_lines++ ))
  done

  if [[ -n "$_shui_detail_fn" ]]; then
    pk_detail_h=${_shui_detail_h:-$_SHUI_PICKER_DETAIL_H}
  elif (( _shui_has_details )); then
    for opt in "${_shui_details[@]}"; do
      k=${#${(@f)opt}}
      (( k > pk_detail_h )) && pk_detail_h=$k
    done
    (( pk_detail_h > _SHUI_PANE_MAX )) && pk_detail_h=$_SHUI_PANE_MAX
    (( pk_detail_h-- ))
  fi

  local -a pk_ids=("${options[@]%%$'\t'*}")
  for (( i = 1; i <= n; i++ )); do
    (( ${_shui_selected_ids[(Ie)${pk_ids[i]}]} )) && selected[i]=1
  done

  for key in ${(s:,:)_shui_bind}; do
    case "$key" in
      tab)   pk_binds+=($'\t') ;;
      space) pk_binds+=(' ') ;;
      *)     pk_binds+=("$key") ;;
    esac
  done

  if [[ -n "$_shui_resume" ]]; then
    _shui_picker_resume "$_shui_resume"
  else
    _shui_picker_lines
    _shui_picker_goto ""
  fi

  if [[ -n "$_shui_footer" ]]; then
    pk_has_footer=1
    on_tick=_shui_picker_footer
    _shui_picker_footer
  fi

  # Inside the screen the picker owns the body.
  _shui_screen_active && _shui_screen_clear
  _shui_picker_render >&2

  local old_stty
  old_stty=$(stty -g </dev/tty 2>/dev/null) || old_stty=""
  [[ -n "$old_stty" ]] && stty -echo -icanon -isig min 1 time 0 </dev/tty >/dev/null
  _shui_cursor hide-cursor >&2

  {
    while true; do
      if ! _shui_read_key --resize="$pk_size"; then
        exit_code=2
        break
      fi
      key="$REPLY"
      if [[ -n "$key" ]] && (( ${pk_binds[(Ie)$key]} )); then
        exit_code=3
        break
      fi
      case "$key" in
        resize) ;;
        up|k)   _shui_picker_move -1 1 ;;
        down|j) _shui_picker_move 1 1 ;;
        home|g) pk_cur=0; _shui_picker_move 1 1 ;;
        end|G)  pk_cur=$(( ${#pk_lines} + 1 )); _shui_picker_move -1 1 ;;
        pgup)   _shui_picker_move -1 $page ;;
        pgdn)   _shui_picker_move 1 $page ;;
        ' ')
          if [[ "${pk_lines[pk_cur]}" == R* ]]; then
            i=${pk_lines[pk_cur]#R }
            selected[i]=$(( ! selected[i] ))
            [[ -n "$on_tick" ]] && $on_tick
          fi
          ;;
        a|A)
          _shui_picker_all && [[ -n "$on_tick" ]] && $on_tick
          ;;
        $'\t') _shui_picker_tab ;;
        enter) break ;;
        esc|q|Q|$'\003') exit_code=130; break ;;
      esac
      _shui_picker_render >&2
    done
  } always {
    [[ -n "$old_stty" ]] && stty "$old_stty" </dev/tty >/dev/null
    _shui_cursor show-cursor >&2
    # Inline, the shell prompt goes under the list; in the screen a newline
    # on the body's last row would scroll the frame up.
    _shui_screen_active || printf '\n' >&2
  }

  if (( exit_code == 3 )); then
    _shui_picker_state "$key"
    _shui_state="$REPLY"
  fi
  return $exit_code
}
