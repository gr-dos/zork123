# Reference story files

The original compiled story files and their licenses, as committed
upstream, kept here byte for byte:

| File | Upstream (stories.lock) |
|---|---|
| `zork1.z3`, `zork1.LICENSE` | historicalsource/zork1 at `97b7b3d6`: `COMPILED/zork1.z3`, `LICENSE` |
| `zork2.z3`, `zork2.LICENSE` | historicalsource/zork2 at `3da96610`: `COMPILED/zork2.z3`, `LICENSE` |
| `zork3.z3`, `zork3.LICENSE` | historicalsource/zork3 at `3ec9ed41`: `COMPILED/zork3.z3`, `LICENSE` |

They are the input to the package (`make` copies them, renamed, into the
ZIP after `scripts/check-stories` verifies them) and the reference
fixtures for later work, such as building the games from their ZIL
source and comparing the result with the originals. Keeping them in
the repository means neither the package nor that comparison depends on
GitHub serving the upstream files; `make check-upstream` shows they
still match.

Do not change these files. A different upstream file is a new entry in
`stories.lock`, with its provenance in PROVENANCE.md.

MIT license, Copyright (c) 2025 Microsoft: see `zorkN.LICENSE`.
