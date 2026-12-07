# zork123 tests

    make test       # host
    make test-dos   # DOS, under DOSBox-X

| File | What |
|---|---|
| `walk.sh` | Plays each walkthrough with the host build of the pinned z16 |
| `dos.sh` | Plays each walkthrough with the released `Z16.EXE` under DOSBox-X (8086, CGA), with 8.3 names, as on GR-DOS |
| `walkthroughs/zorkN.txt` | A complete game: commands, with `# seed:` and `# expect:` lines |
| `transcripts.sha256` | SHA-256 of each game's transcript with the pinned z16 |
| `cache.sh` | The cached z16 (`make z16-exe`, `make z16-host`) against a changed, truncated or missing `z16.exe`, a download with the wrong SHA-256, changed, added and deleted source files, a changed host program and a tree at another commit; offline |
| `release.sh`, `gh-stub` | `scripts/release` against a fake GitHub: a first release, an upload failing part way and the retry, a tag without a release, a missing asset, a complete release left alone, an asset that differs from the build, a published release without its tag, a release list that lags a new release, and API errors |

`make test` also runs `scripts/check-stories` on `reference/`,
`make check-upstream`, `scripts/check-dist`, the reproducibility check
(`make test-repro`), `make test-cache` and `make test-release`; see the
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
