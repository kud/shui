// Spec first, enforced: every component shui exports must have an entry in the
// CLI design system's implementations.json, in shui's own list
// (implementations.shui.components), at the tag shui records in
// tests/spec/VERSION. It reads the vendored copy in tests/spec, never the
// network: `zsh scripts/sync-spec.zsh <tag>` takes a new one. Node runs it at
// check time only; shui itself keeps no runtime dependency.
//
// A component is a command of the shui() dispatcher (each label of its
// `case "$_shui_cmd" in`), named as the spec names it: `shui pill` is `pill`.
// Flag forms (--help, -v) and the plumbing below are not components.
//
// spec-allowlist.txt holds the commands that shipped before their spec. It only
// shrinks: an entry the spec now covers, or one no longer dispatched, fails the
// check until it is removed.
//
//   node scripts/check-spec-first.mjs [--root <dir>]

import { existsSync, readFileSync } from "node:fs"
import { join, resolve } from "node:path"

const KIT = "shui"
const PLUMBING = new Set(["help", "version", "theme"])

const args = process.argv.slice(2)
const root =
  args[0] === "--root" && args[1]
    ? resolve(args[1])
    : resolve(import.meta.dirname, "..")

const read = (path) => readFileSync(join(root, path), "utf8")

const fail = (lines) => {
  console.error(lines.join("\n"))
  process.exit(1)
}

const dispatchedCommands = () => {
  const source = read("shui.zsh")
  const body = source.slice(source.search(/^shui\(\) \{/m))
  const cases = body.match(/case "\$_shui_cmd" in\n([\s\S]*?)\n  esac/)
  if (!cases) fail(['shui.zsh: no `case "$_shui_cmd" in` in shui().'])
  const names = new Set()
  for (const line of cases[1].split("\n")) {
    const label = line.match(/^\s+([^\s()]+)\)/)
    if (!label) continue
    for (const name of label[1].split("|"))
      if (/^[a-z][a-z0-9-]*$/.test(name) && !PLUMBING.has(name)) names.add(name)
  }
  return [...names]
}

const specComponents = () => {
  const versionPath = "tests/spec/VERSION"
  const specPath = "tests/spec/implementations.json"
  for (const path of [versionPath, specPath])
    if (!existsSync(join(root, path)))
      fail([`${path} is missing: run zsh scripts/sync-spec.zsh <tag>.`])
  const tag = read(versionPath).trim()
  const { spec, implementations = {} } = JSON.parse(read(specPath))
  if (`v${spec}` !== tag)
    fail([
      `${specPath} is spec ${spec} but ${versionPath} records ${tag}: run zsh scripts/sync-spec.zsh ${tag}.`,
    ])
  const entry = implementations[KIT]
  if (!entry) fail([`${specPath} has no "${KIT}" implementation entry.`])
  return { tag, ids: new Set(entry.components ?? []) }
}

const allowlisted = () =>
  existsSync(join(root, "spec-allowlist.txt"))
    ? read("spec-allowlist.txt")
        .split("\n")
        .map((line) => line.replace(/#.*/, "").trim())
        .filter(Boolean)
    : []

const exported = dispatchedCommands()
const { tag, ids } = specComponents()
const allowlist = allowlisted()

const missing = exported.filter(
  (name) => !ids.has(name) && !allowlist.includes(name),
)
const covered = allowlist.filter((name) => ids.has(name))
const gone = allowlist.filter((name) => !exported.includes(name))

const problems = []
if (missing.length)
  problems.push(
    `Dispatched with no entry in implementations.json (${KIT}) at ${tag}:`,
    ...missing.map((name) => `  ${name}`),
    "Add it to kud/cli-design-system first (spec, cases, implementations.json), tag it, then sync.",
  )
if (covered.length)
  problems.push(
    `Specified at ${tag}, so no longer a legacy gap:`,
    ...covered.map((name) => `  ${name}`),
    "Remove it from spec-allowlist.txt.",
  )
if (gone.length)
  problems.push(
    "No longer dispatched:",
    ...gone.map((name) => `  ${name}`),
    "Remove it from spec-allowlist.txt.",
  )
if (problems.length) fail(problems)

console.log(
  `Spec first: ${exported.length - allowlist.length} of ${exported.length} commands specified at ${tag}, ${allowlist.length} allowlisted.`,
)
