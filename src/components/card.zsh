#!/usr/bin/env zsh
#
# A record card in three parts, drawn top to bottom:
#   shui headline  the status line: a glyph, a bold name, a note, pills. With
#                  `-- cmd`, the glyph slot turns while cmd runs, then clears.
#   shui lead      the one fact that changes what to do, with an arrow.
#   shui fields    label, value, source tag; groups, and the unset folded.
# Colour, icons and widths follow the timeline's helpers, so the three sit on
# the same grid as `shui timeline` and degrade the same way.

# The glyph for a headline state, coloured: REPLY.
_shui_headline_mark() {
  local state="$1" frame="${2:-0}" colour mark
  local -a frames=(⠋ ⠙ ⠹ ⠸ ⠼ ⠴ ⠦ ⠧ ⠇ ⠏)
  (( glyph[ascii] )) && frames=('-' '\' '|' '/')
  case "$state" in
    done)    mark="${glyph[done]}"    colour="${glyph[success]}" ;;
    failed)  mark="${glyph[stopped]}" colour="${glyph[error]}" ;;
    skipped) mark="${glyph[skipped]}" colour="${glyph[muted]}" ;;
    pending) mark="${glyph[pending]}" colour="${glyph[muted]}" ;;
    asking)  mark="${glyph[asking]}"  colour="${glyph[primary]}" ;;
    opening) mark='◐'; (( glyph[ascii] )) && mark='~'; colour="${glyph[primary]}" ;;
    running) mark="${frames[$(( frame % $#frames + 1 ))]}" colour="${glyph[primary]}" ;;
    *)       return 1 ;;
  esac
  REPLY="${colour}${mark}${glyph[reset]}"
}

# shui headline [--live] [--frame=N] [--pill=variant:text]… STATE NAME [NOTE] [-- CMD…]
_shui_headline() {
  emulate -L zsh
  local name note state arg pill text REPLY
  local -i live=0 frame=0 i=1 rc
  local -a pills cmd
  local -A glyph
  while (( $# )); do
    arg="$1"; shift
    case "$arg" in
      --live)    live=1 ;;
      --clear)   print -rn -- $'\r\e[2K'; return 0 ;;
      --frame=*) frame=${arg#--frame=} ;;
      --pill=*)  pills+=("${arg#--pill=}") ;;
      --)        cmd=("$@"); break ;;
      *)         if [[ -z "$state" ]]; then state="$arg"
                 elif [[ -z "$name" ]]; then name="$arg"
                 else note="$arg"; fi ;;
    esac
  done
  if [[ -z "$state" || -z "$name" ]]; then
    print -u2 "Usage: shui headline [--live] [--frame=N] [--pill=variant:text]… <state> <name> [note] [-- cmd…]"
    return 1
  fi

  if (( $#cmd )); then
    # The command's stdout stays the caller's; the turning glyph goes to the
    # terminal on stderr, and only when there is one.
    if [[ ! -t 2 ]]; then "${cmd[@]}"; return $?; fi
    setopt local_options local_traps no_monitor no_notify
    "${cmd[@]}" &
    local -i pid=$!
    trap 'kill $pid 2>/dev/null; print -rn -u2 -- $'"'"'\r\e[2K'"'"'; return 130' INT TERM
    while kill -0 $pid 2>/dev/null; do
      _shui_headline --live --frame=$i running "$name" "$note" >&2
      (( i++ ))
      sleep 0.08
    done
    wait $pid; rc=$?
    print -rn -u2 -- $'\r\e[2K'
    return $rc
  fi

  _shui_timeline_glyphs
  _shui_headline_mark "$state" "$frame" || {
    print -u2 "shui: unknown headline state '$state' (done failed skipped pending asking opening running)"
    return 1
  }
  text="${REPLY}  ${glyph[bold]}${name}${glyph[reset]}"
  for pill in "${pills[@]}"; do
    if (( glyph[color] )); then text+="  $(_shui_pill "${pill%%:*}" "${pill#*:}")"
    else text+="  [${pill#*:}]"; fi
  done
  [[ -n "$note" ]] && text+="  ${glyph[muted]}${note}${glyph[reset]}"
  if (( live )); then
    print -rn -- $'\r\e[2K'"$text"
  else
    print -r -- "$text"
  fi
}

# _shui_card_line PREFIX INDENT WIDTH TEXT [STYLE]: TEXT wrapped to WIDTH after
# PREFIX, later lines at INDENT spaces, each line in a glyph STYLE. reply: lines.
_shui_card_wrap() {
  local text="$1" style="${3:-}"
  local -i width=$2
  _shui_timeline_wrap $width "$text"
  if [[ -n "$style" && -n "${glyph[$style]:-}" ]]; then
    reply=("${glyph[$style]}"${^reply}"${glyph[reset]}")
  fi
}

# shui lead [--indent=N] [--tag=SOURCE] [--hint=TEXT] TEXT
_shui_lead() {
  emulate -L zsh
  local text="" tag="" hint="" arg arrow='→' pad line REPLY
  local -i indent=3 cols width
  local -a reply lines
  local -A glyph
  for arg in "$@"; do
    case "$arg" in
      --indent=*) indent=${arg#--indent=} ;;
      --tag=*)    tag="${arg#--tag=}" ;;
      --hint=*)   hint="${arg#--hint=}" ;;
      *)          text="$arg" ;;
    esac
  done
  if [[ -z "$text" ]]; then
    print -u2 "Usage: shui lead [--indent=N] [--tag=source] [--hint=text] <text>"
    return 1
  fi
  _shui_timeline_glyphs
  _shui_timeline_cols
  cols=$_SHUI_TIMELINE_COLS
  (( glyph[ascii] )) && arrow='->'
  pad="${(l:indent + ${#arrow} + 1:)}"
  width=$(( cols ? cols - ${#pad} : 0 ))
  (( cols && width < 16 )) && width=16
  _shui_card_wrap "$text" $width
  lines=("${reply[@]}")
  if [[ -n "$tag" ]]; then
    _shui_timeline_width "${lines[-1]}  ${glyph[dot]} $tag"
    if (( ! width || REPLY <= width )); then
      lines[-1]+="  ${glyph[muted]}${glyph[dot]} ${tag}${glyph[reset]}"
    else
      lines+=("${glyph[muted]}${glyph[dot]} ${tag}${glyph[reset]}")
    fi
  fi
  print -r -- "${(l:indent:)}${glyph[primary]}${arrow}${glyph[reset]} ${lines[1]}"
  for line in "${lines[@]:1}"; do print -r -- "${pad}${line}"; done
  if [[ -n "$hint" ]]; then
    _shui_card_wrap "$hint" $width muted
    for line in "${reply[@]}"; do print -r -- "${pad}${line}"; done
  fi
}

# shui fields [--indent=N] [--label-max=N] [--value-max=N] [--unset=LABEL] ROW…
# ROW is label<TAB>value[<TAB>tag]; an empty ROW starts a new group. A row
# with no value joins the folded unset line at the end (none with --unset=).
_shui_fields() {
  emulate -L zsh
  setopt extended_glob
  local arg unset_label="not set" label value tag line pad REPLY
  local -i indent=3 label_max=16 value_max=32 have_unset_opt=0
  local -i cols label_w=0 value_w=0 tag_w=0 room i
  local -a rows labels values tags unset_fields reply lines
  local -A glyph
  for arg in "$@"; do
    case "$arg" in
      --indent=*)    indent=${arg#--indent=} ;;
      --label-max=*) label_max=${arg#--label-max=} ;;
      --value-max=*) value_max=${arg#--value-max=} ;;
      --unset=*)     unset_label="${arg#--unset=}" ;;
      *)             rows+=("$arg") ;;
    esac
  done
  _shui_timeline_glyphs
  _shui_timeline_cols
  cols=$_SHUI_TIMELINE_COLS

  # Split, measure, fold the unset.
  for line in "${rows[@]}"; do
    if [[ -z "$line" ]]; then labels+=(""); values+=(""); tags+=(""); continue; fi
    label="${line%%$'\t'*}" line="${line#"$label"}" line="${line#$'\t'}"
    value="${line%%$'\t'*}" line="${line#"$value"}" tag="${line#$'\t'}"
    if [[ -z "$value" ]]; then unset_fields+=("$label"); continue; fi
    labels+=("$label"); values+=("$value"); tags+=("$tag")
    (( ${#label} > label_w )) && label_w=${#label}
    _shui_timeline_width "$value"; (( REPLY > value_w )) && value_w=$REPLY
    (( ${#tag} > tag_w )) && tag_w=${#tag}
  done
  [[ -n "$unset_label" ]] && (( $#unset_fields )) && (( ${#unset_label} > label_w )) && label_w=${#unset_label}
  (( label_w > label_max )) && label_w=$label_max
  (( value_w > value_max )) && value_w=$value_max

  # The tag column sits after the widest value, capped; on a narrow terminal
  # the value takes the room and its tag drops to a line of its own.
  local -i value_x=$(( indent + label_w + 2 )) tag_col=1
  if (( cols )); then
    room=$(( cols - value_x ))
    (( room < 12 )) && room=12
    if (( tag_w && value_w + 2 + tag_w + 2 > room )); then
      if (( room - tag_w - 4 >= 20 )); then value_w=$(( room - tag_w - 4 ))
      else tag_col=0; (( value_w > room )) && value_w=$room; fi
    fi
    (( value_w > room )) && value_w=$room
  fi
  pad="${(l:value_x:)}"

  # Draw. Leading and doubled gaps are dropped, so callers can pass a group
  # that turned out empty.
  local -i drawn=0 gap=0
  for (( i = 1; i <= $#labels; i++ )); do
    if [[ -z "${labels[i]}" ]]; then gap=1; continue; fi
    (( drawn && gap )) && print -r -- ""
    gap=0 drawn=1
    label="${labels[i]}" tag="${tags[i]}"
    (( ${#label} > label_w )) && label="${label[1,label_w-1]}…"
    _shui_card_wrap "${values[i]}" $(( cols ? value_w : 0 ))
    lines=("${reply[@]}")
    if [[ -n "$tag" ]]; then
      tag="${glyph[muted]}${glyph[dot]} ${tag}${glyph[reset]}"
      _shui_timeline_width "${lines[1]}"
      if (( tag_col && REPLY <= value_w )); then
        lines[1]+="${(l:value_w - REPLY + 2:)}${tag}"
      elif (( tag_col )); then
        lines[1]+="  ${tag}"
      else
        lines+=("$tag")
      fi
    fi
    print -r -- "${(l:indent:)}${glyph[muted]}${(r:label_w:)label}${glyph[reset]}  ${lines[1]}"
    for line in "${lines[@]:1}"; do print -r -- "${pad}${line}"; done
  done
  if [[ -n "$unset_label" ]] && (( $#unset_fields )); then
    (( drawn )) && print -r -- ""
    _shui_card_wrap "${(j:, :)unset_fields}" $(( cols ? cols - value_x : 0 )) muted
    print -r -- "${(l:indent:)}${glyph[muted]}${(r:label_w:)unset_label}${glyph[reset]}  ${reply[1]}"
    for line in "${reply[@]:1}"; do print -r -- "${pad}${line}"; done
  fi
  return 0
}
