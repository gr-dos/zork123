# M2 on DOS: hardware results and speed

What happened when the ports (build/m2) were played on DOS, and why
they are slower than the originals. The ports were built from `main` at
c960c02 (release 1, serial 261207). The hardware test kit is made with
`make hwkit` (#8).

## Hardware test results

The kit's `TEST.BAT` plays six sessions with `Z16.EXE` and compares
each transcript with the one z16's host build gives:

- W1–W3: each walkthrough to the maximum score.
- S1–S3: each save session, which saves, restores, restarts, tries a
  failed restore, and uses OOPS and AGAIN.

| Machine | Run | Result |
|---|---|---|
| DOSBox-X: 8086, CGA, `cycles=max` | `TEST M2` | all six transcripts byte for byte as expected |
| phaistos: a NuXT with an NEC V20 | `TEST M2` | passed |

So far only the automated run has a result. The kit's checklist also
asks for checks by hand: the status line, `$verify`, saving to floppy,
SCRIPT, QUIT and low memory. None of those results have been reported
yet, and no times were taken on phaistos.

## Speed

### Measured

**DOSBox-X at about XT speed** (`cpu cputype=8086`, `cycles=fixed 240`):
z16 `-v` playing the first 100 commands of the Zork I walkthrough.

| Story | BIOS ticks | Time |
|---|---|---|
| Original (release 119) | 4028 | 221 s |
| Port | 6069 | 333 s |

The port takes 1.51 times as long.

**z16's cache:** the host build, `-v`, the whole walkthrough, the
default 64 KiB cache.

| Game | Dynamic memory: original / port | Cache lookups: original / port | Misses: original / port |
|---|---|---|---|
| Zork I | 11 / 16 KiB | 66,309 / 130,992 | 135 / 162 |
| Zork II | 11 / 16 KiB | 62,353 / 125,971 | 149 / 176 |
| Zork III | 12 / 17 KiB | 42,215 / 71,157 | 88 / 105 |

Misses rise by about 20%, but there are only a few hundred of them in a
whole game. Memory is therefore not what makes the ports slower. The
ports do look pages up about twice as often, because they run more code
(below).

### Instructions executed

These counts come from z16 with a counter on every instruction
(`m2/profile`). Each walkthrough was played with the same seed as
`make test-m2`.

| Walkthrough | Original | Port | Ratio |
|---|---|---|---|
| Zork I | 682,923 | 1,086,266 | 1.59 |
| Zork II | 602,885 | 965,705 | 1.60 |
| Zork III | 392,227 | 626,120 | 1.60 |

That ratio matches the measured slowdown. The ports run the same game
logic, but each step takes more Z-machine instructions.

### Where the extra instructions come from

The shares below are of the extra instructions, port minus original.

| Cause | Zork I | Zork II | Zork III |
|---|---|---|---|
| Counter tests compiled as three instructions | 30% | 29% | 31% |
| Loop exits that need an extra jump | 19% | 18% | 17% |
| The translator's run-time helpers | 33% | 35% | 37% |
| The rest, mostly the cost of the extra calls | 18% | 18% | 14% |

**Counter tests.** ZILCH compiles `<IGRTR? CTR .MAX>` and
`<DLESS? CNT 0>` to one `inc_chk` or `dec_chk` instruction. zil2inf
translates them to `++CTR > MAX` and `--CNT < 0`, and Inform 6 compiles
each of those to three instructions: `inc`, `push`, `jg` (or `dec`,
`push`, `jl`).

**Loop exits.** ZILCH ends a `REPEAT` whose last statement is an exit
test with one branch back to the top. zil2inf writes
`while (true) { ...; if (cond) rtrue; }`, which Inform compiles to a
branch over the return followed by a `jump` back.

**Run-time helpers.** zil2inf calls a small routine for some operations
that were one instruction in the original:
- `ZGETPT`, for every `GETPT`: 5–6% of each port's instructions.
- `ZWORD_BYTE`, which calls `ZWORD_INDEX`, which divides: for the
  dictionary bytes the parser reads.
- `ZGETP`, for `GETP`.
- `ZINIT_WORDS`, which runs once at start-up: about 16,000
  instructions, under a second on an XT.

**The hot spot.** Two routines that copy the input buffer every turn,
`INBUF-STUFF` and `STUFF`, account for about 40% of each port's
instructions. Their loops show both of the first two patterns.

`INBUF-STUFF` copies one byte per iteration, 44,640 times in the Zork I
walkthrough. The original runs 3 instructions per iteration:

    loadb    SRC CNT -> sp
    storeb   DEST CNT sp
    dec_chk  CNT 0 ?~loop

The port runs 6:

    loadb    SRC CNT -> sp
    storeb   DEST CNT sp
    dec      CNT
    push     CNT
    jl       sp 0 ?~next
    rtrue
    next: jump loop

### Possible improvements

None of these have been made. Each would have to keep every
transcript as it is (`make test-m2`). Together, the first three
changes would remove roughly 60% of the extra instructions. That would
bring the ports from about 1.6 to roughly 1.25 times the originals'
instruction count. This is an estimate from the counts above, not a
measurement.

1. **Counter tests:** translate `IGRTR?` and `DLESS?` in tests to
   Inform's `@inc_chk` and `@dec_chk`. This would remove about 30% of
   the extra instructions.
2. **Loop exits:** shape `REPEAT` loops so that the exit test is the
   branch back to the top. This would remove up to about 18%.
3. **Properties:** use `@get_prop_addr` (and `@get_prop`) directly when
   the property is a constant that needs none of `ZGETPT`'s special
   cases (an exit, `ADJECTIVE` or `GLOBAL`, a property numbered 64 or
   above). This would remove part of the helpers' share.
4. **Dictionary bytes:** look a word's bytes up without a division in
   `ZWORD_INDEX`. This is smaller.

## Reproducing the counts

    make m2 z16-host
    m2/profile/run          # build/m2-profile

`m2/profile/run` does the following:
1. Builds z16 from the pinned source with `z16-count.patch`, which
   counts the instructions executed at each address and writes the
   counts to `$Z16_PROF`.
2. Compiles each port again with `inform6 -k`, for its routine names,
   and checks that the story is the same bytes as before.
3. Plays each walkthrough with the original and with the port.
4. Prints the totals, the opcodes, the busiest routines and the causes
   above, using `analyse.py` and its small V3 decoder `zdis.py`.
