# zork123

The original Infocom story files of Zork I, II and III, packaged for
[z16](https://github.com/gr-dos/z16) and GR-DOS as a reproducible,
redistributable release ZIP.

| File | Game | Release / serial |
|---|---|---|
| `ZORK1.Z3` | Zork I: The Great Underground Empire | 119 / 880429 |
| `ZORK2.Z3` | Zork II: The Wizard of Frobozz | 63 / 860811 |
| `ZORK3.Z3` | Zork III: The Dungeon Master | 25 / 860811 |

They are the compiled Version 3 stories in Microsoft's MIT-licensed
[historicalsource](https://github.com/historicalsource) repositories,
byte for byte: nothing is recompiled, patched or converted, and building
the package needs no ZILF, .NET or Inform. Where each comes from, and
why the license covers it, is in [PROVENANCE.md](PROVENANCE.md).

## Playing

Download `zork123-VERSION.zip` from the
[releases](https://github.com/gr-dos/zork123/releases) and check it
against its `.sha256`. Since 0.02 the ZIP is a *games root*, following
GR-DOS's game package convention (gr-dos/gr-dos#133): launchers at its
root, beside the game's own resource directory, `ZORK123\` (the same
name in every version; `README.TXT` names the version):

| File | What |
|---|---|
| `ZORK1.BAT`, `ZORK2.BAT`, `ZORK3.BAT` | the launchers |
| `ZORK123\ZORK1.Z3`, `ZORK2.Z3`, `ZORK3.Z3` | the story files |
| `ZORK123\README.TXT` | how to play them |
| `ZORK123\LICENSE.TXT` | Microsoft's MIT license for the story files |
| `ZORK123\ZORK123.LIC` | this repository's MIT license, for the launchers and the packaging |
| `ZORK123\PROVENAN.TXT` | repository, commit, path, release, serial, checksum and SHA-256 of each |

Every name is 8.3, and the launchers and text files have DOS line ends.
No interpreter is included. Unpack the ZIP into the games root (on
GR-DOS, `C:\GAMES`), and with z16 0.01 or later on the PATH (GR-DOS
keeps it in `C:\DOS`), run a game from there:

    C:\GAMES>ZORK1

Each launcher ([`dist/LAUNCH.BAT`](dist/LAUNCH.BAT)) is a plain DOS 4
batch file:

```bat
@ECHO OFF
REM zork123 0.02: Zork I. Run from the directory that holds ZORK123.
IF NOT EXIST ZORK123\ZORK1.Z3 GOTO MISSING
CD ZORK123
Z16 ZORK1.Z3
CD ..
GOTO END
:MISSING
ECHO ZORK123\ZORK1.Z3 not found.
ECHO Run ZORK1 from the directory that holds ZORK123.
:END
```

It uses only relative paths, so the whole games root can be moved or
copied anywhere with its layout intact. It changes back to the games
root when the game ends (best effort: an interrupted game can leave you
in `ZORK123`). It does not change the PATH or the environment, does not
set GRSAVE, and passes nothing else to z16. Run from anywhere else, it
says so and does nothing.

Without the launchers, `Z16 ZORK1.Z3` in `ZORK123` plays a game, as does
any interpreter for V3 stories (Frotz, for example).

## Building

Linux, with GNU Make, Perl 5.36 or later (core modules only) and
python3:

    make            # build/dist/zork123-VERSION.zip and its .sha256
    make test       # verify and play every game (below)
    make test-dos   # play every game, and run every launcher, with
                    # z16.exe under DOSBox-X
    make clean

`make` checks the committed copies in `reference/` against
[`stories.lock`](stories.lock) (size, SHA-256, and the Z-machine header:
version, release, serial, length and checksum, recomputed), copies them
under their package names into `build/stage/root/ZORK123/` with the
text files from `dist/`, writes the launchers into `build/stage/root/`
from `dist/LAUNCH.BAT` (`scripts/launcher`), and writes the ZIP of
`build/stage/root` with `scripts/mkzip`. It downloads nothing.

The ZIP is reproducible: entries sorted, every one stamped with
`SOURCE_DATE_EPOCH` in UTC, fixed modes, no extra fields, deflated at
level 9, as GR-DOS's `mkzip`. `SOURCE_DATE_EPOCH` defaults to the time of
the commit that last changed `VERSION`, so a pull request's CI, its merge
and the release tag all give the same bytes (with the same zlib; this
needs a full clone, not a shallow one). The release notes give the
epoch. `scripts/check-dist` checks the result: exactly the expected
entries, all upper-case 8.3 names, each story identical to its
reference, both licenses and the provenance present, DOS line ends, and
each launcher the template for its game and within the launcher rules.
The rules are an allowlist (`scripts/check-launcher`): every line must be
`@ECHO OFF` (first), `REM`, `ECHO`, a label, `GOTO` to a label of the
file, `IF [NOT] EXIST relative-path GOTO label`, `CD ZORK123`, `CD ..`, or
`Z16` on the launcher's own story, in that order for the last three, with
no `<`, `>`, `|` or `%` anywhere; so no absolute paths, PATH, SET,
variables, CALL, FOR, other programs or command extensions.

## Tests

`make test` needs a C compiler, git and curl as well; `make test-dos`
needs `dosbox-x`. See [tests/README.md](tests/README.md).

| | `make test` (host) | `make test-dos` (DOS) |
|---|---|---|
| Stories | `reference/` against `stories.lock`, and downloaded again from each pinned upstream commit and compared (`make check-upstream`) | — |
| Package | the ZIP checked (entries, 8.3 names, contents, launchers), then rebuilt from a copy of the tree with other modes and times and compared byte for byte; `tests/dist.sh`: broken packages and launchers are refused | the release ZIP itself, unpacked as `C:\GAMES` |
| Interpreter | z16 at the commit of its v0.01 release, host build (`scripts/fetch-z16 src`), rebuilt every run from a source tree restored to that commit if it was changed | the released `z16.exe` 0.01, SHA-256 pinned (`scripts/fetch-z16 exe`), checked every run and fetched again if it differs |
| Caches and release | `tests/cache.sh`: tampered, truncated and wrong-commit z16 caches are not used; `tests/release.sh`: `scripts/release` against a fake GitHub | — |
| Machine | Linux | DOSBox-X, an 8086 with CGA; its own exit status (crash, timeout) is checked too |
| Games | the package's `ZORK1.Z3`, `ZORK2.Z3`, `ZORK3.Z3`, each played to its end: exit status 0, the winning text and 350 of 350, 400 of 400, 7 of 7 | the same |
| Determinism | each game twice, identical; transcript SHA-256s in `tests/transcripts.sha256` | the DOS transcripts are the host ones, byte for byte (after CR LF) |
| Launchers | — | each run from `C:\GAMES`, and from the games root moved whole to `D:\X\PLAY` with no `C:\GAMES` left: its game's opening and QUIT, and back in the games root afterwards; run from `C:\`, its message and no game |

CI runs `make`, `make test`, `make test-dos` and `make test-m2` on every
pull request and push to `main`; its `test` job must pass before a pull
request can merge.

## M2: the games compiled from their ZIL source

Work in progress (gr-dos/zork123#2), not yet in the package: each game
translated from Infocom's ZIL source to Inform 6 and compiled to a
Version 3 story with the pinned Inform 6 alone. There is no Inform
library, ZILF or .NET. See [m2/DESIGN.md](m2/DESIGN.md).

    make m2         # build/m2/zork1.z3, zork2.z3, zork3.z3
    make test-m2    # each port and its original, transcript against transcript

`make m2` needs a C compiler, git, python3 and patch. Each port wins its
walkthrough with the same transcript as its original, except the line
that names its own release. It plays the same under z16 and under
dfrotz (if installed; CI requires it), with the same seed, and saves,
restores and restarts the same. `make test-m2` also runs the
translator's fixtures, checks what an incremental build makes again,
and builds the ports a second time to compare the bytes.

    make hwkit      # build/hwkit: the kit for testing the ports on real DOS
    make test-hwkit # the kit checked, and TEST.BAT run under DOSBox-X

`make hwkit` makes the kit for a real DOS machine:
- the ports and the originals, with z16.exe;
- the walkthroughs and save sessions, with `TEST.BAT` to play them all.
  `TEST M2`, `TEST ORIG` or `TEST BOTH` gives PASS, FAIL or NOT VERIFIED
  (no usable FC), as a result file and as ERRORLEVEL 0, 1 or 2, and
  times each session;
- the transcripts they must give (from the host z16, same seeds);
- `CHECK.SH`, which compares the transcripts again on Linux and reports
  the times and the M2/original ratios;
- the checklist ([hwkit/README.txt](hwkit/README.txt)) for what to try by
  hand.

## Releasing

`main` is protected: changes come only through pull requests, merged
with a regular merge commit after CI passes, for administrators too; no
force pushes or deletion. To release, change `VERSION` in a pull
request. When it is merged, `.github/workflows/release.yml` runs
`scripts/release`, which looks at the tag `vVERSION` and its release:

| State | What happens |
|---|---|
| complete (published, both assets) | nothing; the `.sha256` asset is checked against the ZIP asset |
| new (no tag, no release) | the merge commit is packaged and tested and released |
| tag (a tag, no release) | the tag's commit is packaged, tested and released on that tag, which is not moved |
| incomplete (a draft, or an asset missing) | its commit is packaged and tested again and only the missing assets are added |

A release is created as a draft and published, which creates the tag,
only when `zork123-VERSION.zip` and its `.sha256` are both uploaded; a
failed run leaves a draft that the next run (or running the workflow by
hand) finishes. An asset already uploaded is never replaced: it must be
byte for byte the rebuilt one, or the run fails. Any GitHub API error
other than "not found" fails the run.

## Reference fixtures

`reference/` keeps the original binaries and their license as fixtures
for later milestones (such as rebuilding the games from source and
comparing): see [reference/README.md](reference/README.md).

## License

The story files are © Microsoft, MIT license (`reference/*.LICENSE`,
`ZORK123\LICENSE.TXT` in the ZIP). The walkthroughs come from z16's
tests, MIT. Everything else here, the launchers included, is MIT,
[LICENSE](LICENSE), which the ZIP carries as `ZORK123\ZORK123.LIC`. Zork is a trademark of
its owner; the license grants no trademark rights, and this project is
not affiliated with or endorsed by Microsoft or Activision.
