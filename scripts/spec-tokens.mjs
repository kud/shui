#!/usr/bin/env node
//
// Turns the CLI design system's tokens.json into src/tokens/spec.zsh: plain
// zsh arrays shui sources at load time, so the colour roles and the motion
// constants come from the spec instead of being typed twice. Run by
// scripts/sync-spec.zsh; tests/test-spec.zsh re-runs it to prove the committed
// file still matches tests/spec/tokens.json.
//
//   node scripts/spec-tokens.mjs tests/spec/tokens.json <tag>
//
import { readFileSync } from "node:fs"

const [path, tag] = process.argv.slice(2)
if (!path || !tag) {
  console.error("usage: node scripts/spec-tokens.mjs <tokens.json> <tag>")
  process.exit(2)
}

const tokens = JSON.parse(readFileSync(path, "utf8"))
const { roles, ink } = tokens.color
const { frames, intervalMs } = tokens.motion.spinner

// trackHighlight → TRACK_HIGHLIGHT, the suffix of SHUI_COLOR_* and SHUI_BG_*.
const tokenName = (role) => role.replace(/([A-Z])/g, "_$1").toUpperCase()

// A role the spec leaves off the 256 grid (null) is written empty: shui then
// falls back to its 16-colour index.
const pairs = (entries, field) =>
  entries.map(([name, value]) => `  ${name} '${value[field] ?? ""}'`).join("\n")

const roleEntries = Object.entries(roles)
const inkEntries = Object.entries(ink)

const lines = [
  "#!/usr/bin/env zsh",
  "#",
  `# GENERATED from kud/cli-design-system ${tag} (foundations/tokens.json) by`,
  "# scripts/sync-spec.zsh — do not edit. Take a new spec version with",
  "# `zsh scripts/sync-spec.zsh <tag>` and commit the result.",
  "#",
  "",
  `typeset -g SHUI_SPEC_VERSION='${tag}'`,
  "",
  "# Colour roles, in the spec's order.",
  `typeset -ga SHUI_SPEC_ROLES=(${roleEntries.map(([name]) => name).join(" ")})`,
  "",
  "# Role → the suffix of its SHUI_COLOR_* and SHUI_BG_* tokens.",
  "typeset -gA SHUI_SPEC_ROLE_TOKEN=(",
  roleEntries.map(([name]) => `  ${name} ${tokenName(name)}`).join("\n"),
  ")",
  "",
  "typeset -gA SHUI_SPEC_ANSI256=(",
  pairs(roleEntries, "ansi256"),
  ")",
  "",
  "typeset -gA SHUI_SPEC_ANSI16=(",
  pairs(roleEntries, "ansi16"),
  ")",
  "",
  "# Inks: text drawn on a filled ground (pills, badges).",
  "typeset -gA SHUI_SPEC_INK256=(",
  pairs(inkEntries, "ansi256"),
  ")",
  "",
  "typeset -gA SHUI_SPEC_INK16=(",
  pairs(inkEntries, "ansi16"),
  ")",
  "",
  "# Motion: the spinner's frames and pace.",
  `typeset -ga SHUI_SPEC_SPINNER_FRAMES=(${frames.map((f) => `'${f}'`).join(" ")})`,
  `typeset -gi SHUI_SPEC_SPINNER_INTERVAL_MS=${intervalMs}`,
  "",
]

process.stdout.write(lines.join("\n"))
