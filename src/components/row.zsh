#!/usr/bin/env zsh

# A streaming status row: tag · name · detail.
#
#   shui row success added   MCP_GITHUB_TOKEN "stored in the vault"
#   shui row muted   same    MCP_JENKINS_URL  "vault already matches"
#   shui row warning differs NEO4J_QA_URI     "vault has a different value"
#
# Why not `shui table`: a table measures every column before drawing, so it must
# hold all the rows first. This is for a command that decides one item at a time
# and should say so as it goes — the widths are therefore fixed, not computed.
#
# The name is the column you scan down, so it is the only part left bright: tag
# coloured, name white, detail muted. Dimming the name (as a key/value pair would)
# hides the one thing you are looking for.
#
# A detail that does not fit breaks at a word and hangs under itself, never at
# the terminal's edge in the middle of one. `--fix=` adds the next step on its
# own arrowed line: `--fix="run: ambre status"` draws `→ run: ambre status`, the
# command left bright so it can be read and copied.
#
# Narrow form, under 60 columns: the fix moves under the name, where a command
# has room to stay on one line; and a detail column left with less than 16
# columns gives up its place, the detail going under the name too. A pipe has
# no width and is never wrapped. `--width=N` names the width instead of asking
# the terminal. `--detail=variant` paints the detail in the variant's colour,
# for a row whose detail is the news rather than its context.
#
# Each variant's *word* carries the meaning — "added" vs "differs" — so a row
# still reads with colour stripped, piped, or unseen. Colour only reinforces.

_shui_row() {
  emulate -L zsh
  local tag_width=9 name_width=28
  local -i cols=-1 loud=0
  local -a args=() fixes=()

  while [[ $# -gt 0 ]]; do
    case "$1" in
      --tag-width=*)  tag_width="${1#--tag-width=}";  shift ;;
      --name-width=*) name_width="${1#--name-width=}"; shift ;;
      --fix=*)        fixes+=("${1#--fix=}"); shift ;;
      --detail=*)
        case "${1#--detail=}" in
          variant) loud=1 ;;
          muted)   loud=0 ;;
          *) echo "shui: row: --detail is variant or muted, got '${1#--detail=}'" >&2; return 1 ;;
        esac
        shift ;;
      --width=*)
        if [[ "${1#--width=}" != <1-> ]]; then
          echo "shui: row: --width needs a number, got '${1#--width=}'" >&2
          return 1
        fi
        cols="${1#--width=}"; shift ;;
      --) shift; args+=("$@"); break ;;
      *) args+=("$1"); shift ;;
    esac
  done

  local variant="${args[1]:-muted}" tag="${args[2]:-}" name="${args[3]:-}" detail="${args[4]:-}"
  local color REPLY line fix arrow='→'
  local -a reply lines

  case "$variant" in
    success) color="$SHUI_COLOR_SUCCESS" ;;
    error)   color="$SHUI_COLOR_ERROR"   ;;
    warning) color="$SHUI_COLOR_WARNING" ;;
    info)    color="$SHUI_COLOR_INFO"    ;;
    muted)   color="$SHUI_COLOR_MUTED"   ;;
    *) echo "shui: unknown row variant '${variant}'" >&2; return 1 ;;
  esac

  # The detail is context, so muted, unless the caller says it is the news.
  local detail_color="$SHUI_COLOR_MUTED"
  (( loud )) && detail_color="$color"

  if (( cols < 0 )); then _shui_cols_of 1; cols=$REPLY; fi
  [[ "${_SHUI_ICONS:-}" == ascii ]] && arrow='->'

  # Where the name and the detail start: a tag or a name wider than its column
  # pushes what follows, as printf does.
  local -i tag_w name_w name_x detail_x room under=0
  _shui_timeline_width "$tag";  tag_w=$(( REPLY > tag_width ? REPLY : tag_width ))
  _shui_timeline_width "$name"; name_w=$(( REPLY > name_width ? REPLY : name_width ))
  name_x=$(( 2 + tag_w + 1 ))
  detail_x=$(( name_x + name_w + 1 ))
  room=$(( cols - detail_x ))

  lines=("$detail")
  if (( cols )); then
    _shui_timeline_width "$detail"
    if (( REPLY > room && room < _SHUI_WRAP_MIN )); then
      under=1
      _shui_timeline_wrap $(( cols - name_x )) "$detail"
      lines=("${reply[@]}")
    elif (( REPLY > room )); then
      _shui_timeline_wrap $room "$detail"
      lines=("${reply[@]}")
    fi
  fi

  # Every column ends with a literal space, not merely padding. Padding alone
  # collapses to nothing the moment a value exactly fills its width — an 8-char
  # tag in an 8-wide column renders "attachedid_ed25519" — and a value that
  # overflows the width would run on regardless of how wide it is set. Widths
  # align the common case; the space is what guarantees the columns stay columns.
  if (( under )); then
    printf '  %s%-*s%s %s%s%s\n' \
      "$color" "$tag_width" "$tag" "$SHUI_RESET" \
      "$SHUI_BOLD" "$name" "$SHUI_RESET"
    for line in "${lines[@]}"; do
      printf '%*s%s%s%s\n' "$name_x" "" "$detail_color" "$line" "$SHUI_RESET"
    done
  else
    printf '  %s%-*s%s %s%-*s%s %s%s%s\n' \
      "$color" "$tag_width" "$tag" "$SHUI_RESET" \
      "$SHUI_BOLD" "$name_width" "$name" "$SHUI_RESET" \
      "$detail_color" "${lines[1]}" "$SHUI_RESET"
    for line in "${lines[@]:1}"; do
      printf '%*s%s%s%s\n' "$detail_x" "" "$detail_color" "$line" "$SHUI_RESET"
    done
  fi

  # The next step, under the detail it answers; under the name once the detail
  # column is too narrow to hold a command.
  local -i fix_x=$detail_x lead
  (( under || ( cols && cols < SHUI_NARROW_COLUMNS ) )) && fix_x=$name_x
  local verb tone
  for fix in "${fixes[@]}"; do
    verb="" tone="$SHUI_COLOR_MUTED"
    [[ "$fix" == run:\ * ]] && verb="run: " tone="" fix="${fix#run: }"
    lead=$(( fix_x + ${#arrow} + 1 + ${#verb} ))
    lines=("$fix")
    # A command is never broken: it is there to be copied. Words wrap, and with
    # no line below to give way to, in whatever room is left.
    if (( cols )) && [[ -z "$verb" ]]; then
      _shui_timeline_wrap $(( cols - lead > 8 ? cols - lead : 8 )) "$fix"
      lines=("${reply[@]}")
    fi
    # A command stays bright: it is the one part of the line to copy.
    printf '%*s%s%s %s%s%s%s\n' "$fix_x" "" "$SHUI_COLOR_MUTED" "$arrow" "$verb" \
      "${verb:+$SHUI_RESET}" "${lines[1]}" "$SHUI_RESET"
    for line in "${lines[@]:1}"; do
      printf '%*s%s%s%s\n' "$lead" "" "$tone" "$line" "$SHUI_RESET"
    done
  done
}
