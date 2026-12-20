# shui — Project Instructions

## Overview

shui is a Zsh design system. Primary language: **Zsh**. No external runtime dependencies.

---

## Project structure

```
shui.zsh                  # main entrypoint — loads tokens, icons, theme, components
src/
  tokens/
    colors.zsh            # _shui_color(), _shui_bg_color(), _shui_repeat(), _shui_visible_len()
    colors.zsh also holds _shui_role_sgr() and _shui_theme_roles(): every SHUI_COLOR_/SHUI_BG_<ROLE> from the spec
    spec.zsh              # GENERATED from the CLI design system tokens.json (scripts/sync-spec.zsh): roles, inks, spinner
    contract.zsh          # _SHUI_REQUIRED_TOKENS list + _shui_validate_theme()
  icons/
    unicode.zsh           # base layer — standard Unicode symbols, always sourced first
    nerd.zsh              # Nerd Font PUA glyphs (default, SHUI_ICONS=nerd)
    emoji.zsh             # Unicode emoji  (SHUI_ICONS=emoji)
    none.zsh              # no icons       (SHUI_ICONS=none)
    ascii.zsh             # 7-bit ASCII    (SHUI_ICONS=ascii) — hand-written, layered on none.zsh; the non-UTF-8 fallback
  themes/
    default.zsh           # 256-colour with 16-colour fallback (colours only, no icons)
    minimal.zsh           # 16-colour ANSI (inherits default, overrides colours)
    plain.zsh             # no colour (inherits default, overrides colours + icons with ASCII)
  components/
    text.zsh              # bold, dim, italic, underline, text --color=
    message.zsh           # success, error, warning, info
    layout.zsh            # section, subtitle, subsection, divider, spacer
    badge.zsh             # inline solid-background label; `prod` is bold, uppercase, black on 208, [PROD] without colour
    pill.zsh              # inline rounded-edge tag
    box.zsh               # bordered content block
    table.zsh             # pipe-separated column table
    usage.zsh             # command help in one shape: name, direct/interactive forms, Commands, Options, groups, Examples, See. Plain output pinned byte for byte in tests/fixtures/usage
    progress.zsh          # inline progress bar
    spinner.zsh           # command spinner — wraps a command, exits with its exit code
    timeline.zsh          # one rail from title to ending: start, step, plan, note, raw, confirm, secret, end. Contract in docs/timeline.mdx, fixtures shared with @kud/ink-ui in tests/fixtures/timeline
    loader.zsh            # indeterminate loader — looping indicator (--style=dots|pulse|spinner)
    animation.zsh         # one-shot text effects — typewriter, fade-in
    screen.zsh            # full screen (enter|frame|clear|tick|receipt|leave|active: alternate screen, bars, DECSTBM body, one restore path, pty-tested in tests/test-screen-full.zsh); the older section header + timed command runner; timer-start/timer-end
    tabs.zsh              # live horizontal tab bar — ←/→/1-9 move, enter confirms
    interactive.zsh       # confirm, select, radio, multiselect, input (--validate=email|url|number|<regex>), password (hidden, sudo-style so secure keyboard entry engages; --mask for stars)
    columns.zsh           # multiselect --columns: cell markup, column fitting, detail pane and footer renderer
    picker.zsh            # multiselect --groups/--bind/--detail/--selected/--resume: grouped picker, pinned pane, state hand-back; pty-tested in tests/test-picker.zsh
assets/                   # SVG screenshots embedded in README
completions/
  _shui                   # zsh completion — kept in parity with the dispatcher by tests/test-completion.zsh
scripts/
  demo.zsh                # visual showcase of all components (--interactive for form fields)
examples/
  picker.zsh              # the grouped picker on invented data, full screen (--inline for inline); `mise run demo:picker`
  sync-icons.zsh          # regenerate src/icons/*.zsh from @kud/glyphs
```

---

## Loading order (shui.zsh)

1. `src/tokens/colors.zsh` — utilities available to themes
   then `src/tokens/spec.zsh` — the spec's colour roles and motion constants (generated, do not edit)
2. `src/tokens/contract.zsh` — token list + validation function
3. `src/icons/unicode.zsh` — base Unicode symbols, loaded regardless of icon set **when the locale is UTF-8**.
   Otherwise every `$'\U…'` escape is a fatal "character not in range", so shui skips it and switches any
   set but `none` to `ascii` (escape-free). The check probes the escape itself (one `eval`, no fork).
4. `src/icons/<SHUI_ICONS>.zsh` — overrides `SHUI_ICON_*` tokens for the selected set
5. `src/themes/<SHUI_THEME>.zsh` — sets colour/style tokens (may override icon tokens)
6. `_shui_validate_theme` — aborts if any required token is missing
7. All `src/components/*.zsh`

Themes only define **colours**, and take them from the spec's roles through `_shui_theme_roles` (old hue names such as `SHUI_COLOR_PRIMARY` are deprecated aliases). Icons are owned by icon sets. The `plain` theme is an exception — it overrides icon tokens with ASCII fallbacks intentionally.

`unicode.zsh` defines geometric symbols (`SHUI_ICON_BULLET`, `SHUI_ICON_CIRCLE`, etc.) that work in any terminal. Icon sets can override these — `none.zsh` blanks them; `emoji.zsh` inherits them unchanged. Nerd Font-only tokens (`SHUI_ICON_PL_*`) are defined only in `nerd.zsh` and have no equivalent in other sets.

---

## Generating README screenshots

Screenshots in `assets/` are **PNG files** (SVGs caused flickering on GitHub due to `xlink:href` CSP stripping).

Pipeline: asciinema → svg-term (static frame) → rsvg-convert (SVG → PNG).

```zsh
# 1. Record a cast (must use -f asciicast-v2 — svg-term does not support v3)
asciinema rec /tmp/shui-<name>.cast --cols <W> --rows <H> --overwrite -f asciicast-v2 \
  -c "SHUI_ICONS=emoji zsh -c 'source shui.zsh && <commands>'"

# 2. Convert to SVG — --at 99999 freezes on the final frame (omitting it produces animation)
svg-term --in /tmp/shui-<name>.cast --out /tmp/shui-<name>.svg --width <W> --height <H> --no-cursor --at 99999

# 3. Convert SVG to PNG at 2x for retina clarity
rsvg-convert -z 2 /tmp/shui-<name>.svg -o assets/<name>.png
```

Requirements: `asciinema` (brew), `svg-term-cli` (npm install -g svg-term-cli), `librsvg` (brew install librsvg).

After regenerating SVGs, commit `assets/` alongside any code changes.

---

## Icon files (`src/icons/`)

**The four `src/icons/{unicode,nerd,emoji,none}.zsh` files are GENERATED from [@kud/glyphs](https://github.com/kud/glyphs)** — the shared source of truth for terminal glyphs. Do not hand-edit them. To change or add an icon:

1. Edit `glyphs.json` in @kud/glyphs and release a new version.
2. Bump `GLYPHS_VERSION` in `scripts/sync-icons.zsh`.
3. Run `zsh scripts/sync-icons.zsh` and commit the regenerated files.

The sync fetches @kud/glyphs' escape-safe `ICON_*` zsh files and text-substitutes the prefix into shui's namespace (`sed 's/^ICON_/SHUI_ICON_/'`). **No node, no runtime dependency** — the generated files are plain literal assignments shui sources directly at load time.

`unicode.zsh` gets the state glyphs (success, error, warning, info, arrow, check, cross) from
`UNICODE_STATES` in `scripts/sync-icons.zsh`, because @kud/glyphs has no `unicode` value for them yet;
each is emitted only when upstream does not already provide that name.

`ascii.zsh` is the one hand-written icon file: plain quoted 7-bit literals over `none.zsh`, never an escape
(`tests/test-locale.zsh` enforces both).

Invariants (produced upstream by @kud/glyphs, still enforced by `tests/test-icons.zsh`):

- **Parity** — `nerd.zsh`, `emoji.zsh`, `none.zsh` declare the identical `SHUI_ICON_*` token set (geometrics and the `SHUI_ICON_PL_*` powerline caps included). A set with no glyph for a token still declares it empty. `unicode.zsh` is the thin base layer (geometric shapes only), sourced first.
- **Escape-safe** — `nerd.zsh` uses `$'\UXXXX'` escapes, never raw PUA bytes. Guaranteed by construction upstream, not by hand.
- Never write a literal `SHUI_ICON_<UPPERCASE>` token in a comment inside an icon file — the grep-based parity check counts it as a phantom definition.

Run `mise test` to verify (`tests/test-icons.zsh` checks non-empty values, escape syntax, and parity). To inspect codepoints, see @kud/glyphs' `glyphs.json` — the authoritative `name → { nerd, unicode?, emoji? }` map.

## Versioning

Release through `bin/release.sh` — **not** `git lzv` directly.

```zsh
bin/release.sh patch   # bug fixes
bin/release.sh minor   # new features
bin/release.sh major   # breaking changes
bin/release.sh --sync  # repair drift: write the current tag into both strings
```

Each of the first three refuses to run when `CHANGELOG.md` has no `## [<version>]`
section (`release.yml` would fail after the tag is pushed), then syncs the version
strings and hands off to `git lzv` (commit + tag + push). Add `--dry-run` to any of them to see the target first.

**Why not `git lzv` directly.** It syncs a version into `package.json` and
nothing else. shui has none, so it tags and stops — leaving the two places the
version is actually written untouched:

- `shui.zsh` → `SHUI_VERSION` — what `shui version` tells a user
- `VERSION` — read by the test suite

Nothing in the generic flow writes those, so every direct `git lzv` widened the
gap silently. By v1.1.0 the tag said `1.1.0`, `VERSION` said `0.4.4`, and users
were told `0.1.0`. A version that lies is worse than no version at all.

`k-release` picks `bin/release.sh` up automatically while it stays executable
(its Step 0.5) — so the drift cannot return by someone forgetting.

## Spec first

shui is a kit that implements [kud/cli-design-system](https://github.com/kud/cli-design-system); the spec is the base and shui interprets it, never the other way round. A new component, or a new variant or behaviour of an existing one, starts there: its spec under `components/<name>/`, its conformance cases and its `implementations.json` entry, tagged. Only then does shui implement it against that tag. A component that exists here with no spec behind it is a gap to file upstream, not a precedent.

`mise run check:spec` enforces it in CI: every command of the `shui()` dispatcher needs an entry in `implementations.json` for shui at the tag in `tests/spec/VERSION`. The commands that shipped before their spec are listed in `spec-allowlist.txt`, which only shrinks: never add to it, spec the component instead.

## Syntax checking

```zsh
zsh -n shui.zsh
zsh -n src/**/*.zsh
```
