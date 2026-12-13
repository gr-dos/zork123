# Provenance and licensing

## Sources

Each story file is `COMPILED/zorkN.z3` in its game's repository at the
pinned commit (the newest on 2026-12-06, after the license was added),
used unchanged. [`stories.lock`](stories.lock) is the machine-readable
form of this table; `dist/PROVENAN.TXT`, shipped in the ZIP, repeats it.

| Package name | Repository | Commit | Path | Release | Serial | Checksum | Size | SHA-256 |
|---|---|---|---|---|---|---|---|---|
| `ZORK1.Z3` | [historicalsource/zork1](https://github.com/historicalsource/zork1) | `97b7b3d68c075dd9af7da499c3e9690ada3471fd` | `COMPILED/zork1.z3` | 119 | 880429 | `bf44` | 86838 | `37084966477dff679282de42974b2077156b1bd68fad92a65d4ea94d8eb64d79` |
| `ZORK2.Z3` | [historicalsource/zork2](https://github.com/historicalsource/zork2) | `3da9661098809788a99cef00f00c865c6c204f96` | `COMPILED/zork2.z3` | 63 | 860811 | `4492` | 92524 | `3ae7d5558943e9721f3e4b273c8a7faec1a03a604e1ae4ee1cde472c21cb24ac` |
| `ZORK3.Z3` | [historicalsource/zork3](https://github.com/historicalsource/zork3) | `3ec9ed412b5f3cafe65d83c727d07db1fe4a86a8` | `COMPILED/zork3.z3` | 25 | 860811 | `f645` | 87984 | `b637a242865d059890184164ce8dec28554cc80901dcbf26c740b2d1ed0d4eb8` |

All three are Z-machine version 3; the header checksum of each matches
the sum of its bytes from `$40` to the header's file length, which is
the file's size.

These are the same files, at the same commits and with the same SHA-256,
as the Zork fixtures of z16's tests (`scripts/fetch-fixtures` in
[gr-dos/z16](https://github.com/gr-dos/z16), "Fixtures: provenance and
licences" in its `tests/README.md`), so the games z16 is tested with
and the games this package ships are one set of bytes.

## ZIL sources (M2)

The M2 ports (`make m2`, [m2/DESIGN.md](m2/DESIGN.md)) are translated
from the games' ZIL source in the same repositories, at the same
commits. `reference/zil/zorkN` holds the files a build reads, byte for
byte, with each repository's `LICENSE` and `README.md`.
[`sources.lock`](sources.lock) lists each file with its SHA-256, and
`make check-upstream` downloads them again and compares them. The
build patches the copy it translates where the source's text differs
from the released story's (`m2/patches`). The ports are compiled with
Inform 6.44 ([DavidKinder/Inform6](https://github.com/DavidKinder/Inform6),
Artistic License 2.0, commit `973a81bebcbd613578b1cc6a1b23a009fe06abd8`).
`scripts/fetch-inform6` fetches it by commit and builds it. It is used
as a compiler only. A port holds the translated game and the few
support routines Inform adds to every story it compiles (its veneer),
none of the Inform library.

## History of the files upstream

| Game | Story last changed | License added |
|---|---|---|
| Zork I | 2019-04-15, `5e9a9ce` ("Extensions on Z-Machine Fixed.": renamed to `.z3`) | 2025-11-21, `60aef2f`, merged in `c3735e2` ("License Change") |
| Zork II | 2019-04-15, `0933fda` | 2025-11-21, `557bf81`, merged in `0c48186` ("New License.") |
| Zork III | 2019-04-15, `8c30cac` | 2025-11-21, `1e08b8f`, merged in `500612b` ("Open licensed.") |

The pinned commits come after the license, and only change `README.md`.

## License

Each repository's root `LICENSE` is the MIT license, "Copyright (c) 2025
Microsoft", the same bytes in all three (SHA-256
`98a96c38494df4963951e32b81ec4effebe4c8a812ab8d9e7d185d59e86fe2fc`). It
is a repository-wide license with no exclusions, and `COMPILED/` is part
of each repository, so the story files are "the Software" it licenses:
they may be copied and redistributed provided the copyright notice and
permission notice go with them. The ZIP carries that notice as
`LICENSE.TXT` (the upstream file with DOS line ends; `check-dist`
verifies it is otherwise identical), and `reference/zorkN.LICENSE`
keeps each repository's copy byte for byte.

What the license does not cover:

- the *Zork* name and other trademarks, which are not licensed; the
  package uses the names only to say what the files are;
- other Infocom games and the Inform 6 ports, which are not used.

`make check-upstream` (part of `make test` and CI) downloads every
story and license again from `raw.githubusercontent.com` at the pinned
commits, checks them against `stories.lock`, and compares them with
`reference/`.

## This repository

The scripts, Makefile, tests, documentation and the launchers
(`ZORK1.BAT`, `ZORK2.BAT`, `ZORK3.BAT`, from `dist/LAUNCH.BAT`) are MIT,
[LICENSE](LICENSE). The ZIP carries that notice as `ZORK123\ZORK123.LIC`
(with DOS line ends; `check-dist` verifies it is otherwise identical),
separate from Microsoft's `LICENSE.TXT` for the story files. The walkthroughs in `tests/walkthroughs/` are z16's
(MIT, same copyright holder) at commit `c0a5f04` (z16 v0.01), with new
header lines; they hold commands and short expected phrases only.
