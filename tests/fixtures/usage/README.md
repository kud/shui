# usage fixtures

What `shui usage` prints with colour off, byte for byte: under a pipe, `NO_COLOR`,
`TERM=dumb`, and every icon set. `tests/test-usage.zsh` renders each case and
compares it with `cmp`, so a trailing blank line or a column one space off fails.

| File | Case |
| --- | --- |
| `full.txt` | every section; the reference shape |
| `full-ascii.txt` | the same under a non-UTF-8 locale: `·` becomes `-` |
| `direct-only.txt` | a command with no interactive form |
| `bare.txt` | `--name` alone |
| `bare-no-help-row.txt` | `--name` alone with `--no-help-row` |
| `groups.txt` | two `--group` sections, between Options and Examples |
| `pipes.txt` | pipes after the first one are literal |
| `wrap-44.txt` | 44 columns: descriptions wrap under their own column |
| `own-help.txt` | an `--option` naming `--help` replaces the automatic row |
| `no-help-row.txt` | `--no-help-row` with other options |

`full.colour.txt` is `full.txt` with colour forced on a 256-colour terminal,
escapes written as `^[` by `cat -v`. It is there to be read in review and is not compared by a test: the
test asserts each style on its own line instead.
