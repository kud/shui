#!/usr/bin/env zsh
#
# Conformance with the CLI design system, against shui's own copy of the cases
# in tests/spec (zsh scripts/sync-spec.zsh <tag> takes a new version). Plain
# output is compared byte for byte; styled output is decoded into the spec's
# run notation and compared as cells, never as raw escape bytes.
# Run: zsh tests/test-spec.zsh
#

SHUI_DIR="${0:A:h}/.."
source "${0:A:h}/_harness.zsh"

# Escape codes → {fg=N bg=N b}text{/} runs (docs/styled-runs.md in the spec).
_spec_runs() {
  setopt localoptions extendedglob
  local s="$1" out="" fg="" bg="" b="" open="" key params i
  local -a p
  while [[ -n "$s" ]]; do
    if [[ "$s" == $'\e['(#b)([0-9\;]#)m* ]]; then
      params=$match[1]
      s=${s#$'\e['${params}m}
      p=(${(s:;:)params}); (( ${#p} )) || p=(0)
      i=1
      while (( i <= ${#p} )); do
        case ${p[i]} in
          0) fg= bg= b= ;;
          1) b=1 ;;
          22) b= ;;
          39) fg= ;;
          49) bg= ;;
          38) fg=${p[i+2]}; (( i += 2 )) ;;
          48) bg=${p[i+2]}; (( i += 2 )) ;;
        esac
        (( i++ ))
      done
    else
      key="${fg:+fg=$fg}${bg:+ bg=$bg}${b:+ b}"
      key=${key# }
      if [[ "$key" != "$open" ]]; then
        [[ -n "$open" ]] && out+="{/}"
        [[ -n "$key" ]] && out+="{$key}"
        open=$key
      fi
      out+=${s[1]}
      s=${s[2,-1]}
    fi
  done
  [[ -n "$open" ]] && out+="{/}"
  print -rn -- "$out"
}

# One front-matter value of a case.
_spec_field() {
  sed -n "/^---$/,/^---$/s/^$2: //p" "$1"
}

# Renders one case in a clean shell: colour forced, or NO_COLOR for `none`.
_spec_render() {
  local colour="$1" glyphs="$2"
  shift 2
  if [[ "$colour" == none ]]; then
    env -u FORCE_COLOR NO_COLOR=1 SHUI_ICONS="$glyphs" zsh -c 'source "$1"/shui.zsh; shift; shui "$@"' _ "$SHUI_DIR" "$@"
  else
    env -u NO_COLOR FORCE_COLOR=1 SHUI_ICONS="$glyphs" zsh -c 'source "$1"/shui.zsh; shift; shui "$@"' _ "$SHUI_DIR" "$@"
  fi
}

_t_title "CLI design system $(<"$SHUI_DIR/tests/spec/VERSION")"

for dir in "$SHUI_DIR"/tests/spec/*/cases(/N); do
  component=${${dir:h}:t}
  _t_section "$component"
  for case_md in "$dir"/*.md(N); do
    name=${case_md:t:r}
    actual=$(_spec_render "$(_spec_field $case_md colour)" "$(_spec_field $case_md glyphs)" \
      "$component" "$(_spec_field $case_md variant)" "$(_spec_field $case_md text)"; print -n x)
    actual=${actual%x}
    assert_eq "$name plain" "$(<"$dir/$name.80.txt")" "$(strip_ansi "$actual")"
    if [[ -f "$dir/$name.80.styled.txt" ]]; then
      assert_eq "$name styled" "$(<"$dir/$name.80.styled.txt")" "$(_spec_runs "$actual")"
    fi
  done
done

# ── Colour roles ──────────────────────────────────────────────────────────────
# src/tokens/spec.zsh is generated from tests/spec/tokens.json; the themes read
# every role from it. Values are checked through a loaded shui at a pinned depth.

_t_section "colour roles"

if (( $+commands[node] )); then
  assert_eq "src/tokens/spec.zsh is tokens.json at $(<"$SHUI_DIR/tests/spec/VERSION")" \
    "$(<"$SHUI_DIR/src/tokens/spec.zsh")" \
    "$(node "$SHUI_DIR/scripts/spec-tokens.mjs" "$SHUI_DIR/tests/spec/tokens.json" "$(<"$SHUI_DIR/tests/spec/VERSION")")"
else
  print -r -- "    (node not found: generator check skipped)"
fi

# Prints one variable per line from a clean shell at a terminal depth.
_spec_tokens() {
  local term="$1" theme="$2"; shift 2
  env -u NO_COLOR FORCE_COLOR=1 TERM="$term" SHUI_THEME="$theme" SHUI_ICONS=none zsh -fc '
    source "$1"/shui.zsh; shift
    for v in "$@"; do print -r -- "${(q+)${(P)v}}"; done' _ "$SHUI_DIR" "$@"
}

source "$SHUI_DIR/src/tokens/spec.zsh"
for role in $SHUI_SPEC_ROLES; do
  name=${SHUI_SPEC_ROLE_TOKEN[$role]}
  c256=${SHUI_SPEC_ANSI256[$role]} c16=${SHUI_SPEC_ANSI16[$role]}
  (( c16 >= 8 )) && fg16=$(( 90 + c16 - 8 )) bg16=$(( 100 + c16 - 8 )) || fg16=$(( 30 + c16 )) bg16=$(( 40 + c16 ))
  got=("${(@f)$(_spec_tokens xterm-256color default SHUI_COLOR_$name SHUI_BG_$name)}")
  if [[ -n "$c256" ]]; then
    want_fg=${(q+):-$'\e[38;5;'${c256}m} want_bg=${(q+):-$'\e[48;5;'${c256}m}
  else
    want_fg=${(q+):-$'\e['${fg16}m} want_bg=${(q+):-$'\e['${bg16}m}
  fi
  [[ $role == muted ]] || assert_eq "$role: foreground at 256 colours" "$want_fg" "${got[1]}"
  assert_eq "$role: fill at 256 colours" "$want_bg" "${got[2]}"
  got=("${(@f)$(_spec_tokens xterm-256color minimal SHUI_COLOR_$name)}")
  want_fg=${(q+):-$'\e['${fg16}m}
  assert_eq "$role: 16-colour index under minimal" "$want_fg" "${got[1]}"
done

_t_section "muted text"
got=$(_spec_tokens xterm-256color default SHUI_COLOR_MUTED)
want_fg=${(q+):-$'\e[2m'}
assert_eq "muted text is SGR 2, the spec's muted hex on its ground" "$want_fg" "$got"

_t_section "states"
# tokens.json states: each message is drawn in its state's role.
for state in success error warning info; do
  out=$(env -u NO_COLOR FORCE_COLOR=1 TERM=xterm-256color SHUI_ICONS=unicode zsh -fc \
    'source "$1"/shui.zsh; shui "$2" x 2>&1' _ "$SHUI_DIR" "$state")
  assert_contains "$state message in the $state role" $'\e[38;5;'"${SHUI_SPEC_ANSI256[$state]}m" "$out"
done
out=$(env -u NO_COLOR FORCE_COLOR=1 TERM=xterm-256color zsh -fc \
  'source "$1"/shui.zsh; _shui_spinner_tick 0 x' _ "$SHUI_DIR")
assert_contains "running: the spinner in the accent role" $'\e[38;5;'"${SHUI_SPEC_ANSI256[accent]}m" "$out"
assert_contains "running: the spec's first frame" "${SHUI_SPEC_SPINNER_FRAMES[1]}" "$out"

_t_section "deprecated hue names follow their role"
got=("${(@f)$(_spec_tokens xterm-256color default \
  SHUI_COLOR_PRIMARY SHUI_COLOR_ACCENT SHUI_COLOR_DANGER SHUI_COLOR_ERROR \
  SHUI_COLOR_CYAN SHUI_COLOR_INFO SHUI_COLOR_MAGENTA SHUI_COLOR_GROUP \
  SHUI_COLOR_WHITE SHUI_INK_WHITE SHUI_BG_PRIMARY SHUI_BG_ACCENT)}")
assert_eq "PRIMARY is ACCENT"    "${got[2]}"  "${got[1]}"
assert_eq "DANGER is ERROR"      "${got[4]}"  "${got[3]}"
assert_eq "CYAN is INFO"         "${got[6]}"  "${got[5]}"
assert_eq "MAGENTA is GROUP"     "${got[8]}"  "${got[7]}"
assert_eq "WHITE is the white ink" "${got[10]}" "${got[9]}"
assert_eq "BG_PRIMARY is BG_ACCENT" "${got[12]}" "${got[11]}"

_t_section "motion"
out=$(env NO_MOTION=1 FORCE_COLOR=1 zsh -fc \
  'source "$1"/shui.zsh; shui spinner --success=Built building -- sleep 0.3' _ "$SHUI_DIR")
assert_not_contains "NO_MOTION: no spinner frame" "${SHUI_SPEC_SPINNER_FRAMES[1]}" "$out"
assert_contains     "NO_MOTION: the final line" "Built" "$out"
out=$(env REDUCE_MOTION=1 zsh -fc 'source "$1"/shui.zsh; shui typewriter --delay=1 -- whole' _ "$SHUI_DIR")
assert_eq "REDUCE_MOTION: typewriter lands whole at once" "whole" "$(strip_ansi "$out")"

_t_results
