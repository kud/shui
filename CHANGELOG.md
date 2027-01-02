# Changelog

All notable changes to this project are documented here.

---

## [1.22.0] — 2027-01-02

Follows the CLI design system v0.10.0.

### ✨ Features

- **`shui quote` (`kud/shui#55`)**: a `┆` gutter (`:` in ASCII) in front of words that are not the app's own. `shui quote run -- <command>` shows the command line and its output behind the gutter, keeping colours, progress bars and the exit code; `--plain` leaves a step that may ask for a password on the real terminal, and `--pipe` covers shell functions. `shui quote end ok|warn|fail` closes the block. The live gutter is macOS only; elsewhere the output is left as it is.

### 🎨 Design & Spec

- Synced vendored spec tokens and cases to `kud/cli-design-system@v0.10.0`; `timeline` is now a specified component.

### 🐛 Fixes

- Added the missing caller-variable probes for `kv`, `list` and `tally` (`kud/shui#54`).

---

## [1.21.0] — 2026-12-27

Follows the CLI design system v0.8.0.

### ✨ Features

- **`shui row` narrow form and `--fix` (`kud/shui#50`)**: word-wrapped details with hanging indents, repeatable `--fix=<text>` lines (preserving commands verbatim), `--detail=variant`, `--width=N`, and automatic narrow layout below 60 columns.
- **Summary blocks (`kud/shui#12`)**: added `shui kv` (aligned label/value facts without colons), `shui list` (indented bulleted/state list with optional `--label` header and count), and `shui tally` (single-line state count summary dropping zeros by default).

### 🎨 Design & Spec

- Synced vendored spec tokens and cases to `kud/cli-design-system@v0.8.0` (`kud/shui#51`).
- Replaced the 1.03 MB root `icon.png` with a canonical 512x512 editorial SVG at `assets/icon.svg` (`kud/shui#52`).

---

## [1.20.0] — 2026-12-26

### ✨ Features

- `shui timeline skip [--id=<id>] [--reason=<reason>] <label>`: record a step skipped mid-run (`·` in Unicode, `-` in ASCII), consuming its pending id/label and packing consecutive skipped steps without a blank rail line (`kud/shui#48`, aligned with `kud/cli-design-system#17`).

---

## [1.19.1] — 2026-12-24

### 🐛 Fixes

- Scripts running `set -e` load shui again: since 1.17.0 they stopped in a colour terminal, with no message, before their first line of output.

---

## [1.19.0] — 2026-12-23

Follows the CLI design system v0.5.2.

### 🎨 Design

- `warning` moves from 214 to 220 (bright yellow, 11, at 16 colours), so it no longer reads as the accent orange: the two were 8.7 L\* apart and shared index 3 at 16 colours.
- A list's rows off the cursor no longer fill their pills: stacked fills merged into one slab. `{prod:…}` there is its text in inked bold (as `{strong:…}`, white 252, so a terminal's bold colour cannot turn it into a second accent) and `{pill:…}` its text in `muted`, padded to the pill's width so the column holds still; the cursor row keeps the fill.
- Multiselect ticks are `●` (success) and `○` (muted) instead of `■` and `□`; ASCII draws `*` and `o`.

### ♿ Accessibility

- Full-screen bars use the spec's bar pair on track 236: the title, every key and the current step (marked `▸`) in `bar` 252, the words between keys and the other steps in `barMuted` 247. The right side was 245, 3.8:1 on the bar; 247 is 4.9:1.

### ✨ Features

- `{strong:text}`: inked bold, opt-in. Bold with the `text` role's real foreground (`38;5;252`, `37` at 16 colours, never `39`), so a terminal's own bold colour does not repaint it. `{bold:…}` and every existing bold are unchanged.
- `{secondary:text}` paints the `secondary` role (250), and `SHUI_COLOR_TEXT`, `SHUI_COLOR_BAR` and `SHUI_COLOR_BAR_MUTED` come with the new roles.

---

## [1.18.1] — 2026-12-20

### ♿ Accessibility

- Black ink on pills and badges is now the fixed 256-colour index 16 instead of palette slot 0, following the CLI design system v0.4.1. Themes repaint 0 to 15: under Catppuccin Mocha slot 0 is `#45475A`, which left `FAILED` at 2.9:1 on the error fill. Index 16 stays `#000000` whatever the theme. The `prod` badge and the picker's `{prod:…}` pill move to 16 too, and the grey `{pill:…}` text from 15 to 231. Sixteen-colour output is unchanged.

---

## [1.18.0] — 2026-12-20

### ♿ Accessibility

- Every grey now reaches WCAG AA contrast (4.5:1) on a dark terminal, following the CLI design system v0.4.0. `muted` text moves from dim (SGR 2), whose contrast depended on the theme, to the fixed grey 247; `dim` moves to 245 and `secondary` to 250, so the three neutrals stay three distinct steps.
- The `error`, `group` and `muted` pills and badges take black ink instead of white, which read at 2.4 to 3.2:1 on those fills; black reaches 6.7 to 8.7:1. The muted fill moves from index 8 to 247.

---

## [1.17.0] — 2026-12-20

### 🎨 Design

- The whole theme now comes from the CLI design system's colour roles (spec v0.2.0) instead of hand-typed ANSI codes. `SHUI_COLOR_<ROLE>` and `SHUI_BG_<ROLE>` exist for every role (accent, success, warning, error, info, group, link, added, removed, secondary, muted, dim, track…), plus `SHUI_INK_BLACK` and `SHUI_INK_WHITE`. Messages, rows, the timeline and the spinner move to the spec's values (success 79, warning 214, error 203, info 117, group 176), so they stay readable under any terminal palette. ([fa6a411](https://github.com/kud/shui/commit/fa6a411))
- Badges take their fill from the role and their ink from the pill spec, so a badge and a pill of the same variant match. `accent` and `group` badges are new.
- `SHUI_COLOR_ACCENT` is now the spec's accent, the orange `PRIMARY` used to be; it was a blue (110). Usage section heads and `subsection` keep the blue through a new `SHUI_COLOR_HEADING`. `--color=accent` on `text`, `divider`, `fence` and `typewriter` is now orange.

### ✨ Features

- `NO_MOTION` / `REDUCE_MOTION` are honoured: `spinner` runs the command and prints only its final line, `loader` shows its message once, `typewriter` and `fade-in` print the text in one go. The spinner's frames and 80 ms interval come from the spec.

### ⚠️ Deprecated

- The hue names stay for one release as aliases of their role: `SHUI_COLOR_PRIMARY` → `ACCENT`, `DANGER` → `ERROR`, `CYAN` → `INFO`, `MAGENTA` → `GROUP`, `WHITE` → `SHUI_INK_WHITE`, `BOLD_WHITE` → `SHUI_BOLD` + `SHUI_INK_WHITE`, and `SHUI_BG_PRIMARY` → `SHUI_BG_ACCENT`.

---

## [1.16.1] — 2026-12-20

### 🐛 Fixes

- White pill text stays white under any terminal theme. The error, muted and group pills (and raw 0-255 fills) now ink with 256-colour index 231 instead of ANSI 15, which themes such as Catppuccin Mocha repaint as grey. The vendored spec cases follow the CLI design system v0.2.0.

---

## [1.16.0] — 2026-12-19

### 🎨 Design

- Pills follow the CLI design system pill spec (v0.1.0). `primary` and `major` move from yellow to orange, the quiet grey pill moves to 8, and the text on dark pills is bright white. The variants are success, error, warning, info, accent, muted and group; the old names stay as aliases and a raw 0-255 fill still works. Colours come from `SHUI_PILL_FILL` and `SHUI_PILL_INK` in the default theme. `tests/test-spec.zsh` checks plain output byte for byte and styled output cell by cell against vendored spec cases, and `scripts/sync-spec.zsh` refreshes them from a spec tag.

---

## [1.15.0] — 2026-12-19

### ✨ Features

- `shui clear-below` erases from the cursor down, for a block you redraw in place. With the full screen up it stops at the bottom of the body, so the footer bar survives, which a raw `\e[J` does not. The components page gains a Cursor section listing every cursor verb.

---

## [1.14.0] — 2026-12-19

### ✨ Features

- A record card in three new components. `shui headline` draws a status line (glyph, bold name, pills, muted note); with `-- cmd` its glyph slot turns while the command runs and the line clears after, the command's stdout left untouched. `shui lead` draws the one fact that changes what to do, with an arrow, a source tag and a hint. `shui fields` draws label, value and source tag in aligned columns: the tag column is capped so one long value moves only its own tag, values wrap on a terminal, the tag drops below on a narrow one, and unset fields fold into one `not set` line. All three read the same with no colour or in ASCII. `mise run demo:card` shows them on invented data.

---

## [1.13.0] — 2026-12-18

### ✨ Features

- `shui screen receipt --clear -- <line>…` replaces the queued receipt instead of adding to it, so a flow can keep its receipt current as it goes and a Ctrl-C at any point leaves only the latest one. With no screen up, `--clear` alone prints nothing.

### 🐛 Fixes

- The full screen no longer redraws itself at 80 by 24 when a key wait cannot read the window size for a moment: the bars kept a stale tail on the right and the body's region shrank. A size it cannot read is now no resize.

---

## [1.12.1] — 2026-12-18

### 🐛 Fixes

- Environment cells are pills now, the shape `shui pill` draws: `{prod:prod}` is bold black on orange with rounded Nerd Font caps, and the new `{pill:staging}` is a quiet grey pill for every other environment. Text stays as written (`prod`, not `PROD`). Without colour or a Nerd Font they read `[prod]`, `[staging]`, and each cap counts as one cell, so columns stay aligned.

---

## [1.12.0] — 2026-12-18

### ✨ Features

- `shui multiselect --columns` can group its rows with `--groups=<array>` (one `mode:title` per row): headers with counts that the cursor steps over, a `collapsed` group shown as one line until `tab` opens it, and a `done` group shown as one muted line of its ids, still tickable once opened. `a` ticks the cursor's group. ([f00cfc9](https://github.com/kud/shui/commit/f00cfc9b38d8e9700eba9d43061afbd63e839302))
- `--bind=v,tab` hands chosen keys back to your script: exit 3, a state line, then the ticked ids. `--resume=<state>` and `--selected=<array>` reopen the picker exactly where it was.
- `--detail=<function>` draws a pane for the highlighted row, pinned above the footer: it never moves as the list scrolls or a group opens, inside `shui screen` and inline.
- Inside `shui screen`, the `--footer` line goes to the screen's footer bar, so it can carry the keys and a live count such as `⏎ rotate 3`. The picker redraws itself when the window is resized.
- Cells take `{prod:prod}` for the bold PROD badge (`[PROD]` without colour), and a cell of `—` is drawn blank.
- Try it on invented data: `zsh examples/picker.zsh` (or `mise run demo:picker`).

---

## [1.11.0] — 2026-12-18

### ✨ Features

- `shui screen enter|frame|clear|tick|receipt|leave|active` runs your script on the alternate screen: a top bar, a scrolling body and a footer bar pinned to the last row. Existing shui output prints into the body unchanged. ([e3f09a2](https://github.com/kud/shui/commit/e3f09a2e4ca9376c8766de30ebc4ec9c367a49a5))
- One restore path serves `leave`, `exit`, the end of the script, Ctrl-C and TERM: the terminal is put back, then lines queued with `shui screen receipt` print in the main screen. Your own INT/TERM trap is restored and still runs, and an open timeline closes its rail first.
- The frame redraws when the window is resized, and prompts and lists size themselves to the body, even inside `$(…)`.
- Without a terminal, with `TERM=dumb` or with `SHUI_NO_SCREEN=1`, every `screen` call does nothing: output stays inline and `receipt` prints at once.
- `shui screen <title> -- <command>` works as before.
- `shui badge prod [text]` prints a bold, uppercase black-on-orange badge, or `[PROD]` without colour.

---

## [1.10.0] — 2026-12-18

### ✨ Features

- `shui timeline` shows the steps still to come as dimmed `○` rows under the live line, at most five with `and N more` on the fifth; they are hidden when piped or under 12 rows. ([3e0188e](https://github.com/kud/shui/commit/3e0188e22750c22f32cbcfc8a07b5c0cbe51f6d9))
- Steps can carry an id: `--steps="id:Label|…"` declares them (bare labels still work), and `step --id=<id>` takes the entry off the plan whatever the finished label says.
- `shui timeline plan "id:Label|…"` replaces the steps still to come when the work changes shape mid-run.
- `shui timeline secret [--id=<id>] <label>` asks for one hidden line on the rail into `$REPLY`, with echo off so secure keyboard entry engages. It exits 1 on closed input, 2 with no terminal and 130 on Ctrl-C.
- The contract is written up in `docs/timeline.mdx`, with a new shared fixture, `plan-changed.txt`.

---

## [1.9.2] — 2026-12-18

### 🐛 Fixes

- Every component takes `--` as end of options: what follows is text, never a flag, so `shui info -- -h` and `shui text -- "--force is dangerous"` print as written. Pickers take it before the prompt, as `multiselect` already did. Without `--` nothing changes. ([df358ed](https://github.com/kud/shui/commit/df358ed7c16aa04a769b61d3e98b01e4e4ff2c4a))
- A message of `-n` or `-e` is no longer swallowed by `echo` when colour and icons are off.

---

## [1.9.1] — 2026-12-18

### ✨ Improvements

- `shui usage` gets a restrained colour pass, by weight before hue: the name is bold in the primary colour, headings are bold in the accent, what you type (commands, flags, examples) is bold, and placeholders such as `<path>` are muted italic. Descriptions stay plain. With colour off the output is the same bytes as 1.9.0. ([a200bac](https://github.com/kud/shui/commit/a200bac18a1134dac3332ff869690ba4232e55b5))

---

## [1.9.0] — 2026-12-18

### ✨ Features

- `shui usage` renders a command's help in one shape: a `name · summary` title, then Usage with a row per `direct` and `interactive` form, Commands, Options, free groups, Examples and a See line. Entries are `term|description`; the `-h, --help` row is added unless `--no-help-row` is passed. No colour, glyph or box carries meaning, so a pipe gets the same text. ([be2100f](https://github.com/kud/shui/commit/be2100f02a2ace1bd4a48d29ddd09e818652cd8f))

### 🐛 Fixes

- An empty glyph no longer leaves a blank cell and gutter before a label (`SHUI_ICONS=none`, `TERM=dumb`).
- A missing terminal no longer writes to stderr when the width is read.
- Hyphens are counted once when the locale is not UTF-8.

---

## [1.8.0] — 2026-12-16

### ✨ Features

- `shui timeline` draws one rail from title to ending, for a command that runs top to bottom: `start`, `step`, `note`, `raw`, `confirm` and `end`. It always says what did not run, and a pipe gets the same words without colour, spinner or wrapping. See `docs/async.mdx` for how to call it and `docs/timeline.mdx` for what each line means. ([bf0c22b](https://github.com/kud/shui/commit/bf0c22b9736683ffe66561c50163289cd8618c12))
- `shui timeline step` runs a command and returns its exit code. Its output is shown when it fails, and kept in `$SHUI_TIMELINE_OUTPUT` either way. `--detail` puts the last line beside the label, and `--terminal` hands over the keyboard and the screen, for a passphrase for example.
- `shui timeline confirm` takes Enter as no unless `--default=y` is given, ignores keys typed before the question, and exits 2 when there is nobody to ask.
- Ctrl-C during a timeline stops the step and the processes under it, calls the `--on-interrupt` function, draws the ending and exits 130. A second Ctrl-C quits at once.

Under `SHUI_QUIET=1` a timeline draws nothing, but its steps still run and keep their exit codes.

---

## [1.7.0] — 2026-11-24

### ✨ Features

- `shui password` now reads like `sudo`: echo off, line mode, so terminals switch on Secure Keyboard Entry while you type. A muted `(typing hidden)` hint replaces the stars. ([69eb540](https://github.com/kud/shui/commit/69eb54054c8afd21cea532af5408ccfd633c5b4e))
- `shui password --mask` keeps the old one-star-per-key prompt, at the cost of Secure Keyboard Entry staying off.

### 🔄 Changed

- Ctrl-C in `shui password` is now a real SIGINT, not a swallowed key. A script that traps `INT` sees exit 130; an untrapped script is killed, where the prompt used to absorb it and return 130. The terminal is restored either way.
- Ctrl-D on an empty line in `shui password` exits 2.

---

## [1.6.0] — 2026-11-21

### ✨ Features

- `multiselect` can lay its options out as a table. `--columns=<spec>` turns each row into `id<TAB>cell<TAB>cell…` and fits the columns to the terminal. Each column in the spec is `align:width:drop`. One flexible `*` column stops growing at its widest cell, `*N` sets a minimum for it, and the columns with the highest drop numbers disappear first when the terminal is narrow.
- Four opt-in companions to `--columns`: `--header` draws a heading row, `--keys` replaces the key hint, `--details=<array>` shows a fixed-height pane under the list that follows the cursor, and `--footer=<function>` runs in a subshell with the ticked ids whenever the ticks change, so a total can follow the selection.
- Cells accept `{success|warning|error|info|muted|bold:text}` markup, drawn with the theme's tokens, with `{{` and `}}` to write a literal brace. A malformed flag exits 1 before anything is drawn. See `docs/async.mdx` and the new README screenshot.

### 🔄 Changed

- `multiselect` now marks the cursor row with the pointer (`❯`) and a blank of the same width on the other rows, so every row is indented two columns more than before.
- The cursor row's label is drawn bold instead of in the primary colour. Colour alone vanished under the `plain` theme and failed colour-blind users.

### 🐛 Bug Fixes

- Under `SHUI_ICONS=none`, `radio` and `multiselect` show `>` for the pointer and `[x]` / `[ ]` for the boxes instead of nothing, so the cursor and the ticks stay visible.
- `radio` and `multiselect` restore echo and the cursor even when something fails mid-prompt, rather than leaving the terminal half-configured.

---

## [1.5.1] — 2026-11-21

### 🐛 Bug Fixes

- `radio` and `multiselect` work with lists taller than the terminal. Each redraw moved the cursor up one row per option, and once the list outgrew the screen the cursor stopped at the top row, so every keypress stacked a fresh copy of the list below the last one and the picker became unusable. A long list now shows a window that scrolls with the cursor, under a quiet position line (`12–30 of 76`, plus `· 3 selected` in `multiselect`). PgUp/PgDn move a page and Home/End jump to either end. A short list draws exactly as before.
- A label or hint wider than the terminal no longer wraps onto a second row and throws the redraw out. The hint is cut first, then the label, each ending in `…`; what is printed on stdout is still the full label. Tabs, newlines and escape sequences inside an option are drawn as plain text, and the option still comes back as given. A terminal resized between keypresses is measured again on the next redraw.
- Ctrl-C in `radio`, `multiselect`, `tabs` and `password` cancels like `q` (exit 130) and hands the terminal back. It used to arrive as a signal that killed the calling script mid-prompt, leaving echo off and the cursor hidden.
- Keys arrive whole: Delete, PgUp and other multi-byte keys no longer leave a stray `~` behind, which `password` added to the value unseen. Arrow keys in application mode (`\eOA`) work too.
- A prompt whose terminal disappears mid-answer exits 2 instead of returning what had been typed so far (`password`) or spinning on a dead tty.
- `radio` with no options exits 1 instead of printing an empty "choice", as `tabs` already did; `multiselect` with no options no longer moves the cursor up a row on every keypress.
- `confirm --default=Y` (or `yes`) now means yes in the hint as well as the answer; the hint used to show `y/N` while Enter answered yes.
- `tabs` fits a narrow terminal: tabs that do not fit around the active one collapse into `…`, and the description line is cut to the width.
- `spinner`, `loader`, `progress --inline` and `animation fade-in` cut what they redraw to the terminal's width, so a long message no longer walks down the screen one row per frame.
- `spinner` no longer prints job-control notices (`[1] 12345`, `[1] + done`) when called from an interactive shell.
- `progress` with a total of 0 shows 100% instead of failing with a division by zero, and a count past the total is capped rather than drawing a bar longer than `--width`.

---

## [1.5.0] — 2026-11-21

### ✨ Features

- Icons follow @kud/glyphs 0.4: thin powerline caps (`SHUI_ICON_PL_CAP_*_THIN`) and keyboard-key glyphs (`SHUI_ICON_KEY_*`) in every icon set, and the unicode set gains the state glyphs ✓ ✗ ⚠ ℹ →.

### 🐛 Bug Fixes

- shui loads under a non-UTF-8 locale (a bare `C` or `POSIX`) instead of failing with "character not in range" and a broken theme.
- Prompts no longer answer for a user who is not there. `confirm`, `select`, `radio`, `multiselect`, `input`, `password` and `tabs` read from `/dev/tty`, and with no controlling terminal (cron, CI, a detached `setsid`, an agent's subprocess) that open failed: `shui confirm --default=y` then returned yes, consent nobody gave, after leaking "no such device or address: /dev/tty"; `--default=n` returned 1, which a caller could not tell from a real "no"; `input` returned its default; and `radio`, `multiselect` and `tabs` spun forever, redrawing on every failed read. Each prompt now checks for a terminal before drawing anything, and without one prints `shui: no terminal to ask; pass --yes` to stderr and exits 2.
- `shui error` and `shui warning` print to stderr, so `x=$(cmd)` or `cmd | jq` no longer captures a diagnostic as data. `success`, `info` and `muted` stay on stdout, and callers that already add `>&2` are unaffected.
- `shui print-link` and `shui hyperlink` follow the colour gate: on a pipe or under `NO_COLOR` they print plain text — `text (url)`, or the URL alone when it is the text — instead of raw OSC 8 escapes. `FORCE_COLOR` brings the escapes back.
- `SHUI_ICONS=unicode` keeps the unicode icons. Since the 0.4 glyph sync the explicit setting fell through to "icon set 'unicode' not found, falling back to nerd" and loaded Nerd Font glyphs over the unicode layer; it is now honoured silently.

---

## [1.4.0] — 2026-09-30

### ✨ Features

- `shui multiselect` now takes options as `label<TAB>hint`, the same convention `radio` already had. Hints show as an aligned column in the secondary grey, and only the chosen labels are printed. Options without a tab behave as before. ([59808ab](https://github.com/kud/shui/commit/59808abdb0fe99ffccf39a5de7c1c7ea11045df5))

---

## [1.3.1] — 2026-09-30

### 🐛 Bug Fixes

- Every interactive list (`select`, `radio`, `multiselect`) no longer redraws one row too low. Each component ran `stty … </dev/tty >/dev/tty` to enter raw mode, and on macOS's own `/bin/stty` that exact combination prints "stdout appears redirected, but stdin is the control descriptor" to stderr. The line landed between a list's first draw and its first redraw, so the cursor-up arithmetic was out by one from then on: in `shui multiselect` the top option appeared twice as soon as you moved the cursor (seen in `ambre brew builds`). The earlier fix in 1.2.3 ([176094d](https://github.com/kud/shui/commit/176094ddb0f4eba492c2a33d7ff3b32806d668ec)) pointed stdout at `/dev/tty` to keep piped logs clean, but on macOS that target triggers the warning too. `stty`'s stdout now goes to `/dev/null`, which is quiet at a terminal and when piped. The same change covers `confirm`, `input`, `password` and the `tabs` bar. ([59b0497](https://github.com/kud/shui/commit/59b0497783de831fa22db88d0c5b09fd09ae6124))

---

## [1.3.0] — 2026-09-16

### ✨ Features

- shui is one of two renderers of the same terminal design system — `@kud/ink-ui` is the reference — and this release is the first slice of converging on it ([kud/plans#87](https://github.com/kud/plans/issues/87)). Colour now goes through one gate instead of two: `NO_COLOR` and a non-TTY stdout strip every escape sequence, across every theme and every component, not just `badge` and `pill` as before — previously piping `shui table`, `shui section`, or almost anything else through `less` or a log file left raw ANSI in the output, because only those two components checked `NO_COLOR` themselves. `FORCE_COLOR` outranks both, the same precedence chalk gives ink-ui, so a script piped through `less -R` or a test harness can ask for colour back. The check happens once at source time using `tput` and `-t 1` against real stdout, deliberately outside any command substitution — a `$(...)` capture pipe is never a terminal, so testing inside one would always read as "no colour". ([b202a2f](https://github.com/kud/shui/commit/b202a2f4ba015aef37963f90496f53f6bc1d8f12))
- The default theme now carries `@kud/ink-ui`'s own token values instead of a 256-colour approximation of them. Semantic colours ink-ui names by ANSI colour (`green`, `yellow`, `cyan`, `red`, `magenta`) now follow the terminal's own palette instead of being pinned to fixed 256-colour cells; `primary` is ink-ui's accent `#FF8C00` and `secondary` is `#999999`, both taking the nearest 256-colour cell. `warning` moves from orange to yellow and `info` from blue to cyan to match. A new `group` token (magenta) joins the semantic set. Muted text is now SGR 2 (dim) — exactly what ink-ui's `dimColor` emits — replacing italic on a fixed grey 240: a fixed grey reads as body text on light themes and drops below the floor on very dark ones, and terminal italic's actual failure mode is reverse video, which inverts the emphasis it was meant to lower. `shui section` headings drop primary-yellow entirely and render bold in the default foreground instead — a heading is structure, not a claim, and primary-yellow reads as a warning in ink-ui's own vocabulary. The `minimal` theme's colour literals go through the same gate as everything else, help text gains a COLOUR block documenting `NO_COLOR`/`FORCE_COLOR`, and a new `tests/test-color-gate.zsh` pins the precedence and the one-shot semantic rulings — the test harness now exports `FORCE_COLOR=1` so existing colour-dependent coverage keeps testing real escape sequences under the piped test run instead of silently degrading to plain text. Not in this release, deliberately: the default icon set stays `nerd` — moving it to unicode waits on `@kud/glyphs` gaining a `unicode` variant for the status glyphs. ([b202a2f](https://github.com/kud/shui/commit/b202a2f4ba015aef37963f90496f53f6bc1d8f12))

### 🐛 Bug Fixes

- `shui row`'s default tag column widens from 8 to 9 characters, so common real-world tags like `untracked` and `snapshots` pad correctly instead of falling into the overflow path; test coverage grows to cover them. ([2dccb65](https://github.com/kud/shui/commit/2dccb650cb933bab8761ede34317ddb5091f3754))

---

## [1.2.4] — 2026-08-27

### 🐛 Bug Fixes

- `shui loader --duration=N` could hang forever when called from a script, because `EPOCHSECONDS` was never populated — that parameter comes from the `zsh/datetime` module, which an interactive profile generally loads and a plain `zsh script.zsh` never does. Unset, it reads as empty in arithmetic, so `(( EPOCHSECONDS < end ))` evaluated as `0 < N` and stayed true forever: the loader spun until killed, across all three styles (`dots`, `pulse`, `spinner`). It worked flawlessly when tried by hand in a terminal, which is exactly why it went unnoticed — the failure only shows up in the one shape nobody sits and watches. `shui debug-timing` hit the same gap more quietly, reporting every operation as `0s`. `shui.zsh` now calls `zmodload zsh/datetime` at load time, so every component gets it rather than whichever one happened to need it next. A new regression test, `tests/test-loader.zsh`, pins the fix — it first proves the hang is real by unloading the module and watching the loader spin, so the termination checks that follow aren't passing by finding nothing. ([8cb4dcf](https://github.com/kud/shui/commit/8cb4dcf))

---

## [1.2.3] — 2026-08-17

### 🐛 Bug Fixes

- `_shui_visible_len` now measures **characters**, not bytes. It counted bytes (`wc -c`), so every multi-byte character made its caller pad short by bytes-minus-characters: a table cell holding an em dash came out two columns narrow and walked the right-hand border off the grid, and boxes and rows drifted the same way. The padding maths in the callers was correct throughout — only the measurement was wrong, which is why it survived every table anyone had drawn with it. Astral-plane emoji now count as two columns to match the emoji icon set, while Nerd Font PUA glyphs stay single-width. ([5d261d1](https://github.com/kud/shui/commit/5d261d1))
- The same function no longer shells out. It ran `echo | sed | wc | tr` — four forks — for **every cell of every table**, which on a machine with an endpoint-security agent inspecting each `exec` cost roughly 235ms per call: a 230-row table took 47 seconds to measure. It is now pure zsh parameter expansion, ~3600x faster on that workload, and dropping `echo` also stops a value containing a literal `\t` or `\n` being mangled before it is measured. ([5d261d1](https://github.com/kud/shui/commit/5d261d1))
- Interactive prompts (`confirm`, `select`, `radio`, `multiselect`, `input`, `password`) and the tabs bar now redirect **stdout**, not just stdin, to `/dev/tty` when putting the terminal into raw mode via `stty`. Previously, piping shui's output to a log file left stdin still pointed at the real terminal while stdout went elsewhere — GNU `stty` treats that as a mismatch and prints "stdout appears redirected, but stdin is the control descriptor" into the log on every single prompt. BSD `stty` never raised it, so the noise was invisible locally and only showed up on hosts where GNU coreutils comes first on `PATH`. ([176094d](https://github.com/kud/shui/commit/176094ddb0f4eba492c2a33d7ff3b32806d668ec))

---

## [1.2.1] — 2026-07-20

### 💥 Breaking Changes

- `shui tabs` was reshaped from a two-level picker into a live horizontal tab bar — ←/→ or 1-9 move between tabs, enter confirms. Callers written against the old two-level flow need updating. ([354ae1b](https://github.com/kud/shui/commit/354ae1b))

---

## [1.2.0] — 2026-07-20

### ✨ Features

- `shui fence` gained `--color=<type>` and `--char=C`, bringing it in line with `divider`, which had both already. The colour tints the **label only** — the rule stays muted, so a section header reads as a heading rather than a stripe of colour across the terminal. It mirrors ink-ui's `Header`, which pairs a bold title with a dim subtitle. `shui fence "keys" --color=error` now gives `── keys ─────────────` with a red bold label, which is what a labelled rule wanted to be all along. ([d565a60](https://github.com/kud/shui/commit/d565a60))
- New interactive components: `tabs`, a masked `password` field, and `--validate=email|url|number|<regex>` on `input`. ([02d3261](https://github.com/kud/shui/commit/02d3261))
- Zsh completion for `shui`, kept in parity with the dispatcher by `tests/test-completion.zsh`. ([a53d2a5](https://github.com/kud/shui/commit/a53d2a5))
- `SHUI_ICON_KEY` and `SHUI_ICON_FILE` added across all icon sets. ([01d0023](https://github.com/kud/shui/commit/01d0023))

<details>
<summary>🔧 Internal changes</summary>

- New `tests/test-fence.zsh` (13 assertions) pins the two properties that are easy to break and invisible in review: every render is exactly `$_SHUI_TERMINAL_WIDTH` visible columns whatever the label length, and `--color` never leaks into the rule. The width assertions count **characters, not bytes** — the rule uses U+2500 at 3 bytes each, so a byte-based length reads triple and would hide real overflow.
- `shui fence --help` and the main `shui help` listing now document both flags.
- The icon generator moved from a node script to a zsh sync script, removing the last runtime dependency from the toolchain. ([398da5e](https://github.com/kud/shui/commit/398da5e), [86d34f9](https://github.com/kud/shui/commit/86d34f9))

</details>

---

## [1.1.1] — 2026-07-17

### 🐛 Bug Fixes

- `shui row` now emits a literal separator after each column instead of relying on width padding alone — padding collapses to nothing the moment a value exactly fills its column (an 8-char tag like `attached` in the 8-wide default rendered `attachedid_ed25519`), and does nothing at all once a value overflows. Columns now stay columns for any input.
- `shui version` had been reporting `0.1.0` while the git tag said `1.1.0` — `git lzv` was tagging releases without ever writing `SHUI_VERSION` or `VERSION`. Both are now synced from the tag before every release, closing the gap for good ([#0fc19e1](https://github.com/kud/shui/commit/0fc19e11dc8f8ab87ccd0d3de18e2b5ab3886ad3)).
- `shui row` is now listed in the main `shui help` output — it previously only had its own per-command help and was easy to miss.

<details>
<summary>🔧 Internal changes (1 commit)</summary>

- Add `bin/release.sh`, which syncs `SHUI_VERSION`/`VERSION` from the tag before handing off to `git lzv`; `--sync` repairs existing drift without cutting a release, `--dry-run` previews the target version. `CLAUDE.md` now documents it as the required release path ([#0fc19e1](https://github.com/kud/shui/commit/0fc19e11dc8f8ab87ccd0d3de18e2b5ab3886ad3)).

</details>

---

## [1.1.0] — 2026-07-17

### ✨ Features

- Add a new `row` streaming status-row component for reporting items one at a time as they happen, without buffering all input first the way `table` does ([#aa130b8](https://github.com/kud/shui/commit/aa130b86e8ee54b1ae2c747ad5d2e5c6d10d2a6d))
- Add geometric (bullet, circle, square, triangle, diamond), pointer, and npm icon tokens across every icon set (nerd, emoji, none), a new `_shui_prompt()` component, and a CI workflow running `mise lint` + `mise test` on every push and PR ([#0a83dfa](https://github.com/kud/shui/commit/0a83dfafa9182a2f8a3359447e7c6ea9ce2c3170))
- Interactive components (`select`, `radio`, `multiselect`) gained vim-style navigation — `j`/`k` to move, `g`/`G` to jump to first/last, `q`/`Q` to cancel — plus a fix for the escape-key ambiguity that could misfire on fast keypresses ([#ffb4d89](https://github.com/kud/shui/commit/ffb4d89443293330e992910b5c02126181889e02))
- Redesign `radio` visuals: a pointer (❯) icon replaces the circle for the selected option, unselected options use blank space instead of an empty circle, and descriptions move to a higher-contrast colour ([#c9ef362](https://github.com/kud/shui/commit/c9ef3625e68abf370d1a02cadf8c76713c3b62e2))

### 🐛 Bug Fixes

- Fix a padding bug in interactive prompts where multi-byte or Nerd Font pointer glyphs threw off column alignment ([#96209e0](https://github.com/kud/shui/commit/96209e0bf583703dd6961bf0ec11b3f3952d6164))
- Prompt labels in `select`, `radio`, `multiselect`, and `input` now render bold, matching the visual weight of the rest of the UI ([#faf2166](https://github.com/kud/shui/commit/faf2166067717f33ac016f4983b674c907f4a062))
- Fix a `grep` false-positive that could corrupt the raw-glyph count check on icon definitions ([#bed67aa](https://github.com/kud/shui/commit/bed67aa1ea0a8b7c8492cf44889f1a78e776f49b))

### 📝 Documentation

- Slim the README down to a GitHub front page aligned with the canonical kud-site shape, with full docs living on kud.io ([#606a0c0](https://github.com/kud/shui/commit/606a0c04dc651d7b85c918945adce4e78c02b136))
- Reframe shui as a design system on the landing page — component showcase, theme engine — with emoji headings for easier scanning ([#e4706f7](https://github.com/kud/shui/commit/e4706f726affeab091d1526ab96540f21f801254))

<details>
<summary>🔧 Internal changes (2 commits)</summary>

- refactor(icons): replace raw glyph bytes with `$'\UXXXX'` escape sequences in icon definitions, keeping the source ASCII-safe and diff-friendly, enforced by new icon tests ([#5409ce7](https://github.com/kud/shui/commit/5409ce78d4e4152d7a9d89cbf52c49a09638b420))
- chore: remove the obsolete GitHub Pages workflow now that docs live on kud.io/projects ([#1fc8335](https://github.com/kud/shui/commit/1fc8335be3d626718a54272d22843b4e9abc8983))

</details>

---

## [1.0.2] — 2026-06-17

### 🐛 Bug Fixes

- Remove double-dim on radio/multiselect description rendering ([#818642d](https://github.com/kud/shui/commit/818642d))

---

## [1.0.1] — 2026-04-25

### 🐛 Bug Fixes

- Restore cursor visibility in radio and multiselect ([#be8a5cc](https://github.com/kud/shui/commit/be8a5cc))

---

## [1.0.0] — 2026-04-24

### ✨ Features

- Add unified `shui message <type> <text>` API for inline messages

### ⚠️ Deprecations

- Deprecate `info-simple`, `warning-simple`, `success-simple`, `error-simple` in favour of `shui message` — legacy functions still work but print migration warning to stderr

---

## [v0.4.13] — 2026-04-12

<details>
<summary>🔧 Internal changes (1 commit)</summary>

- style(interactive): align radio descriptions and dim secondary text ([#1f809e4](https://github.com/kud/shui/commit/1f809e4))

</details>

---

## [v0.4.12] — 2026-04-12

### ✨ Features

- Support optional muted descriptions in radio options ([#49bb3e3](https://github.com/kud/shui/commit/49bb3e3))

---

## [v0.4.11] — 2026-04-12

### ✨ Features

- Add radio and multiselect components ([#bdb5991](https://github.com/kud/shui/commit/bdb5991))

### 🐛 Bug Fixes

- Replace numbered input with arrow-key navigation for radio/multiselect ([#4f04544](https://github.com/kud/shui/commit/4f04544))

---

## [v0.4.10] — 2026-04-12

<details>
<summary>🔧 Internal changes (1 commit)</summary>

- test(components): add comprehensive tests for banner and screen components ([#5e012e3](https://github.com/kud/shui/commit/5e012e3))

</details>

---

## [v0.4.9] — 2026-04-12

<details>
<summary>🔧 Internal changes (1 commit)</summary>

- style(banner): add trailing blank line after closing bar for breathing room ([#8f28389](https://github.com/kud/shui/commit/8f28389))

</details>

---

## [v0.4.8] — 2026-04-12

<details>
<summary>🔧 Internal changes (1 commit)</summary>

- style(banner): remove hardcoded bold styling from content text ([#bc15fdb](https://github.com/kud/shui/commit/bc15fdb))

</details>

---

## [v0.4.7] — 2026-04-12

### 📝 Documentation

- Simplify box and table markup in docs ([#b65888c](https://github.com/kud/shui/commit/b65888c))

---

## [v0.4.6] — 2026-04-12

### 📝 Documentation

- Update landing page with examples section and copy improvements ([#16fd18d](https://github.com/kud/shui/commit/16fd18d))

---

## [v0.4.5] — 2026-04-12

### ✨ Features

- Redesign documentation homepage with new CSS ([#a9cd7f9](https://github.com/kud/shui/commit/a9cd7f9))

---

## [v0.4.4] — 2026-04-12

<details>
<summary>🔧 Internal changes (1 commit)</summary>

- ci(docs): add GitHub Pages deploy workflow ([#7fc9ca7](https://github.com/kud/shui/commit/7fc9ca7))

</details>

---

## [v0.4.3] — 2026-04-11

### 🐛 Bug Fixes

- Route display output to stderr for command substitution ([#035cf15](https://github.com/kud/shui/commit/035cf15))

---

## [v0.4.2] — 2026-04-11

### ✨ Features

- Add fence component for labeled dividers ([#dc2629a](https://github.com/kud/shui/commit/dc2629a))

---

## [v0.4.1] — 2026-04-11

### 🐛 Bug Fixes

- Improve accent colour for colourblind accessibility ([#faa1031](https://github.com/kud/shui/commit/faa1031))

<details>
<summary>🔧 Internal changes (1 commit)</summary>

- style(message): add italic styling to muted output ([#291d702](https://github.com/kud/shui/commit/291d702))

</details>

---

## [v0.4.0] — 2026-04-11

### ♻️ Refactoring

- Introduce unicode base layer, clarify loading order ([#dbb5d25](https://github.com/kud/shui/commit/dbb5d25))

---

## [v0.3.12] — 2026-04-11

### ♻️ Refactoring

- Use icon variables for cap glyphs in pill ([#eb2465a](https://github.com/kud/shui/commit/eb2465a))

---

## [v0.3.11] — 2026-04-11

### 🐛 Bug Fixes

- Reset Zsh styling after subsection bullet ([#28fa9f4](https://github.com/kud/shui/commit/28fa9f4))

---

## [v0.3.10] — 2026-04-11

<details>
<summary>🔧 Internal changes (1 commit)</summary>

- style(layout,icons,theme): harmonise accent colour and geometric icons ([#143fbe7](https://github.com/kud/shui/commit/143fbe7))

</details>

---

## [v0.3.9] — 2026-04-11

### 🐛 Bug Fixes

- Replace unsupported robot icon with JetBrains Mono compatible glyph ([#d0fe309](https://github.com/kud/shui/commit/d0fe309))

### ♻️ Refactoring

- Reorganise Nerd Font glyphs into semantic sections with U+XXXX codepoints ([#0ece018](https://github.com/kud/shui/commit/0ece018))

---

## [v0.3.8] — 2026-04-10

### ✨ Features

- Add `--label` flag to separate timer display from title ([#ffe553c](https://github.com/kud/shui/commit/ffe553c))

---

## [v0.3.7] — 2026-04-10

<details>
<summary>🔧 Internal changes (1 commit)</summary>

- style(pill): use Powerline rounded caps for pill rendering ([#e1e24da](https://github.com/kud/shui/commit/e1e24da))

</details>

---

## [v0.3.6] / [v0.3.5] — 2026-04-10

### ✨ Features

- Add `timer-start` and `timer-end` for per-step timing ([#a9a85ac](https://github.com/kud/shui/commit/a9a85ac))

### 📝 Documentation

- Document `timer-start` and `timer-end` features ([#6e81c9c](https://github.com/kud/shui/commit/6e81c9c))

---

## [v0.3.4] — 2026-04-10

### ♻️ Refactoring

- Remove pulse effect support from animation ([#4187b4b](https://github.com/kud/shui/commit/4187b4b))

---

## [v0.3.3] — 2026-04-10

### ♻️ Refactoring

- Include title in screen timer and remove bullet from muted messages ([#65e61cd](https://github.com/kud/shui/commit/65e61cd))

---

## [v0.3.2] — 2026-04-10

### 📝 Documentation

- Document loader component and update components list ([#c9d7bf4](https://github.com/kud/shui/commit/c9d7bf4))

---

## [v0.3.1] — 2026-04-10

### ✨ Features

- Add extended icons for languages and tools ([#f93ba4e](https://github.com/kud/shui/commit/f93ba4e))

---

## [v0.3.0] / [v0.2.14] — 2026-04-10

### ✨ Features

- Add screen layout section with timing ([#264927c](https://github.com/kud/shui/commit/264927c))

---

## [v0.2.13] — 2026-04-10

<details>
<summary>🔧 Internal changes (1 commit)</summary>

- style(layout): replace subtitle arrow with diamond glyph ([#bef3667](https://github.com/kud/shui/commit/bef3667))

</details>

---

## [v0.2.12] — 2026-04-10

<details>
<summary>🔧 Internal changes (1 commit)</summary>

- chore(core): prevent multiple sourcing of shui.zsh ([#b1014ca](https://github.com/kud/shui/commit/b1014ca))

</details>

---

## [v0.2.11] — 2026-04-10

<details>
<summary>🔧 Internal changes (1 commit)</summary>

- style(banner): add leading newline to banner bar ([#9951b47](https://github.com/kud/shui/commit/9951b47))

</details>

---

## [v0.2.10] — 2026-04-10

### ✨ Features

- Add new Nerd Font icons for languages and tools ([#28e52f4](https://github.com/kud/shui/commit/28e52f4))

---

## [v0.2.9] — 2026-04-09

### 🐛 Bug Fixes

- Adjust muted message formatting ([#5e5d838](https://github.com/kud/shui/commit/5e5d838))

---

## [v0.2.8] — 2026-04-09

### 📝 Documentation

- Add Nerd Font icon usage and inspection rules to README ([#7ae7af2](https://github.com/kud/shui/commit/7ae7af2))

---

## [v0.2.7] — 2026-04-09

<details>
<summary>🔧 Internal changes (1 commit)</summary>

- test(icons): add icon set integrity tests and harness update ([#d33420c](https://github.com/kud/shui/commit/d33420c))

</details>

---

## [v0.2.6] — 2026-04-09

### ♻️ Refactoring

- Replace box-drawing with left-border bar design for banner ([#12b108f](https://github.com/kud/shui/commit/12b108f))

---

## [v0.2.5] — 2026-04-09

### ✨ Features

- Add banner component, simplify prompts, improve text/progress/confirm ([#a8f6f45](https://github.com/kud/shui/commit/a8f6f45))

---

## [v0.2.4] — 2026-04-09

### 🐛 Bug Fixes

- Support y|n default for `shui confirm` ([#02181fa](https://github.com/kud/shui/commit/02181fa))

---

## [v0.2.3] — 2026-04-09

### ♻️ Refactoring

- Move demo.zsh to scripts/ and remove antidote plugin entry point ([#0dc640d](https://github.com/kud/shui/commit/0dc640d))

---

## [v0.2.2] — 2026-04-09

<details>
<summary>🔧 Internal changes (1 commit)</summary>

- chore(plugin): add shui.plugin.zsh plugin loader ([#f4f63b3](https://github.com/kud/shui/commit/f4f63b3))

</details>

---

## [v0.2.1] — 2026-04-09

### 📝 Documentation

- Add development section with task runner and test info to README ([#5647294](https://github.com/kud/shui/commit/5647294))

---

## [v0.2.0] — 2026-04-09

<details>
<summary>🔧 Internal changes (1 commit)</summary>

- test: add shared Zsh test harness and modernise tests ([#409f76b](https://github.com/kud/shui/commit/409f76b))

</details>

---

## [v0.1.2] — 2026-04-08

<details>
<summary>🔧 Internal changes (1 commit)</summary>

- test: add comprehensive tests for components ([#e3d28b6](https://github.com/kud/shui/commit/e3d28b6))

</details>

---

## [v0.1.1] — 2026-04-08

### ✨ Features

- Add iTerm2 badge support for progress and spinner ([#762ff40](https://github.com/kud/shui/commit/762ff40))

---

## [v0.1.0] — 2026-04-08

### ✨ Features

- Scaffold shui — fluid terminal UI for Zsh ([#c19ab47](https://github.com/kud/shui/commit/c19ab47))
- Add icon set selection with emoji and none variants ([#9bc7abc](https://github.com/kud/shui/commit/9bc7abc))
- Phase 1 — close API gap with ui-kit.zsh ([#eed61b7](https://github.com/kud/shui/commit/eed61b7))
- Update README with PNG pipeline and install methods ([#072f809](https://github.com/kud/shui/commit/072f809))

### 🐛 Bug Fixes

- Fix local variable leaks, table column split, and ANSI escape quoting ([#6fa1a2e](https://github.com/kud/shui/commit/6fa1a2e))

### 📝 Documentation

- Enhance intro with branding and badges ([#9ed8b28](https://github.com/kud/shui/commit/9ed8b28))
- Restructure and expand component docs ([#322feae](https://github.com/kud/shui/commit/322feae))
- Clarify svg-term usage for final frame ([#184e732](https://github.com/kud/shui/commit/184e732))
- Update component SVG screenshots ([#2c01db2](https://github.com/kud/shui/commit/2c01db2))

<details>
<summary>🔧 Internal changes (3 commits)</summary>

- chore(root): add MIT License file ([#be3cce2](https://github.com/kud/shui/commit/be3cce2))
- chore(readme): remove embedded image references and metadata ([#bea5e91](https://github.com/kud/shui/commit/bea5e91))
- test(feat-close-api-gap): add comprehensive test suite for API gap closure ([#b80625c](https://github.com/kud/shui/commit/b80625c))

</details>
