# zork123 tests

    make test       # host
    make test-dos   # DOS, under DOSBox-X

| File | What |
|---|---|
| `walk.sh` | Plays each walkthrough with the host build of the pinned z16 |
| `dos.sh` | Under DOSBox-X (8086, CGA), with the release ZIP unpacked as `C:\GAMES` and the released `Z16.EXE` in `C:\DOS`: each walkthrough played to its end, each launcher run from `C:\GAMES` and from the games root moved to `D:\X\PLAY` (no `C:\GAMES` left), and a launcher run from the wrong directory |
| `dist.sh` | `scripts/check-dist` against broken packages: missing, extra, non-8.3 and lower-case names, a changed story, launchers with LF ends, not from the template, or breaking the launcher allowlist (`scripts/check-launcher`: absolute and root paths, PATH, SET, conditional SET or CD, IF ERRORLEVEL and `==`, FOR, other programs and games, Z16 twice or with options, the wrong order, variables, redirection in ECHO and REM, CALL, command extensions, parent directories, GRSAVE, labels missing, unknown or doubled, lower case); and missing, changed, LF-ended or swapped licenses (`LICENSE.TXT`, `ZORK123.LIC`) |
| `m2.sh` | `make test-m2`: each walkthrough and save session played with the original story and with its M2 port (`build/m2`), each in an empty directory, with the pinned z16 (the port must win, with the original's transcript but for its release line) and with dfrotz (the same transcript; required with `M2_REQUIRE_DFROTZ=1`, as in CI); both must end cleanly (exit status 0, nothing on standard error but dfrotz's `EOT`) |
| `saves/zorkN.txt` | Save, change the game, restore, restart and restore again, a failed restore, OOPS and AGAIN; `# seed:`, and `# saved:` the number of saves and restores that must succeed |
| `zil2inf.sh`, `zil2inf/` | `make test-zil2inf`: translator fixtures, small ZIL programs with hand-written expected output (`NAME.out`), run under z16 and dfrotz, or the error zil2inf must refuse them with (`NAME.err`) |
| `m2-build.sh` | `make test-m2-build`: in a copy of the tree, offline, the cached Inform 6 built again when replaced, when CFLAGS change and when its source changed; a patch removed, added or changed, M2_RELEASE and SOURCE_DATE_EPOCH changed: exactly the right games made again, with the right text, release and serial number, and the first build's bytes when put back |
| `hwkit.sh` | `make test-hwkit`: the hardware test kit (`make hwkit`): exactly its files, 8.3 upper-case names, CR LF line ends (LF in `CHECK.SH`), `SHA256.TXT`, the `BIN\ELn.COM` bytes, a filled-in README (release, serial number, full SHA-256 of `Z16.EXE` and of each port), each port's release line in every session; `CHECK.SH` on matching, changed and missing transcripts, a z16 failure on DOS with a matching transcript, a missing or unfinished `RESULT.TXT`, DOS `TIME` output in several formats and across midnight, partial sums and ratios with times missing or a session failed, and the play and whole-run times from `ALL.TIM`; and under DOSBox-X (required with `HWKIT_REQUIRE_DOS=1`, as in CI) `TEST.BAT` on a copy with shortened walkthroughs: PASS with an FC that agrees (and `CHECK.SH` comparing the transcripts for real, with stale save files left in `RUN\`), NOT VERIFIED with no FC, FAIL with an FC that differs and with a story z16 cannot load, and the ERRORLEVEL for each |
| `walkthroughs/zorkN.txt` | A complete game: commands, with `# seed:` and `# expect:` lines |
| `transcripts.sha256` | SHA-256 of each game's transcript with the pinned z16 |
| `cache.sh` | The cached z16 (`make z16-exe`, `make z16-host`) against a changed, truncated or missing `z16.exe`, a download with the wrong SHA-256, changed, added and deleted source files, a changed host program and a tree at another commit; offline |
| `release.sh`, `gh-stub` | `scripts/release` against a fake GitHub: a first release, an upload failing part way and the retry, a tag without a release, a missing asset, a complete release left alone, an asset that differs from the build, a published release without its tag, a release list that lags a new release, and API errors |

`make test` also runs `scripts/check-stories` on `reference/`,
`make check-upstream`, `scripts/check-dist`, the reproducibility check
(`make test-repro`), `make test-dist`, `make test-cache` and
`make test-release`; see the
README, "Tests". `dos.sh` fails if DOSBox-X itself fails or times out
(`ZORK123_DOS_TIMEOUT`, default 1800 seconds), or if its batch file does
not run to the end, and keeps its work directory then.

## The interpreter

`scripts/fetch-z16` pins z16 0.01: the source by its commit,
`c0a5f04df089fa2630032ad1c7b0cbe982338104` (the release's), fetched
with git into `build/z16/src` and built with `make host`; and the
released `z16.exe` by SHA-256
(`3c19ea118f14d4b79b5ac2837db073d8640731e9a0d8fe8d8ae68776c12ea56b`, the
same file GR-DOS's `dist16/lock` ships). To move to a newer z16, change
the version, commit and SHA-256 together, and record the transcripts
again if they change (below).

## Walkthroughs

Each plays its game from the start to the end in stream mode (input
redirected) with the fixed seed of its `# seed:` line (`z16 -s SEED`),
so every run is the same game. A walkthrough passes when z16 exits 0
(the game ended, here by `quit` at the final prompt) and every
`# expect:` phrase is in the transcript: the winning text, and the
score line at the maximum.

| Game | Seed | Commands | Moves | Result |
|---|---|---|---|---|
| Zork I | 1 | 374 | 384 | "Your score is 350 (total of 350 points)" |
| Zork II | 1 | 322 | 335 | "Your score would be 400 (total of 400 points)" |
| Zork III | 2 | 220 | 240 | "Your potential is 7 of a possible 7" |

The host run plays each game twice and requires identical transcripts,
and compares each with `transcripts.sha256`. The DOS run makes its
transcripts' CR LF into LF and compares them with the same file, so the
DOS program is shown to play exactly the game the host build does. To
record the file again (after changing the z16 pin):

    make build/z16/src/build/host/z16 stage
    ZORK123_RECORD=1 sh tests/walk.sh build/z16/src/build/host/z16 build/stage/ZORK123

The walkthroughs are z16's `tests/walkthroughs/zork{1,2,3}.txt` at
`c0a5f04` (MIT, same copyright holder), with the header replaced: two
`# expect:` lines (z16 checks only the winning text) and a note of the
source. They contain commands and short phrases, no game text beyond
that. `KEEP=1` keeps a run's work directory, with every transcript.

## Launchers

`dos.sh` runs each launcher as `COMMAND /C ZORKN <SHORT.IN >OUT`: DOS
does not redirect a batch file's own input, but the child shell's
handles are the files, and z16, run from the batch file, inherits them.
DOS keeps one current directory per drive for every program, so `CD`
afterwards shows where the launcher left the parent shell. The session
is `look`, `quit`, `y`, which is the same for any random seed: the
launchers run z16 without `-s`, as a player would, so the full
walkthroughs are played with `z16 -s SEED` on the same unpacked files
instead.

The relocated run happens in a second DOSBox-X session after `C:\GAMES`
is removed, so a launcher that named the original place would fail
there. The launchers' text is checked statically too, by
`scripts/check-dist` (and `dist.sh` checks that check).
