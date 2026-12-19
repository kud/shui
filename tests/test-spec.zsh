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

_t_results
