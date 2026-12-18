# Timeline fixtures

The expected output of the [timeline contract](../../../docs/timeline.mdx). shui and [kud/ink-ui](https://github.com/kud/ink-ui) both test against these files. Change one here first, then in both kits.

Each file is the **final screen**: what is left once the command has exited, without colour, with trailing spaces trimmed and one newline at the end. The live line and its spinner are never in a fixture. The rows still to come under the live line are live too, so they are pinned by the tests rather than by a fixture.

Unless the table says otherwise: title `Release 1.4.0`, announced steps `Check`, `Build`, `Publish`, the question `Publish 1.4.0?` between `Build` and `Publish`, Enter means no, 80 columns, a terminal, Unicode glyphs.

| File                       | What happens                                                                                                                   | Ending                                               | Exit |
| -------------------------- | ------------------------------------------------------------------------------------------------------------------------------ | ---------------------------------------------------- | ---- |
| `normal.txt`               | `Check` is done with `212 tests`, `Build` with `4s`, the answer is `y`, `Publish` is done                                      | done, `1.4.0 is published.`                          | 0    |
| `ascii.txt`                | the same, without UTF-8                                                                                                        | the same                                             | 0    |
| `declined.txt`             | the same, but the answer is `n`, or Enter                                                                                      | skipped, `Nothing was published.`                    | 0    |
| `failed.txt`               | 40 columns. `Build` fails with `exit 1`, then on a new line `src/index.ts: missing export`                                     | stopped, `Nothing was published.`                    | 1    |
| `failed-early.txt`         | `Check` fails with `3 tests failed`                                                                                            | stopped, `Nothing was published.`                    | 1    |
| `interrupted-step.txt`     | Ctrl-C while `Build` runs                                                                                                      | stopped, `Nothing was published.`                    | 130  |
| `interrupted-question.txt` | Ctrl-C at the question                                                                                                         | stopped, `Nothing was published.`                    | 130  |
| `could-not-ask.txt`        | the question cannot be drawn                                                                                                   | skipped, `Nothing was published.`                    | 0    |
| `piped.txt`                | output is not a terminal, so nothing is asked                                                                                  | skipped, `Nothing was published. Re-run with --yes.` | 0    |
| `notes.txt`                | 40 columns. Title `Commit`, one announced step `Commit`. The note below, then raw output, then `Commit` is done with `1a2b3c4` | done, `1 commit created.`                            | 0    |
| `notes-aligned.txt`        | the same in 54 columns, the narrowest width where a note lines up with the steps                                               | the same                                             | 0    |
| `plan-changed.txt`         | Steps announced as `check:Run the tests`, `build:Build it`, `publish:Publish it`. `Ran the tests` (id `check`) is done with `212 tests`, then the plan becomes `build:Build it`, `sign:Sign it`, `publish:Publish it`, and `Built it` (id `build`) fails with `src/index.ts: missing export` | stopped, `Nothing was published.`                    | 1    |

The note in both has four lines, the second one empty:

```text
feat(parser): accept a trailing comma in every list

- keep the old error for a double comma, because scripts match on it
- see https://example.com/issues/a-very-long-address/that-cannot-fit/412
```

Its raw output is one line, longer than the window, printed untouched:

```text
hook: lint passed, 12 files checked, nothing to fix
```

The terminal itself folds that line, so the fixture holds it unfolded. Compare it as one line, or compare the bytes rather than the screen.
