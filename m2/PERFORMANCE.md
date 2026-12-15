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
whole game. In this configuration, then, memory is not what makes the
ports slower. The ports do look pages up about twice as often, because
they run more code (below).

This was measured on the host, with the default 64 KiB cache, which was
also the cache in the DOSBox-X timing. It does not rule out memory
costs on DOS:
- **A smaller cache.** A machine with less free memory, or `-c` set
  lower, has fewer pages resident. The ports' larger code would then
  miss more often than the figures above.
- **The disk.** On a floppy or a slow hard disk, each miss costs far
  more than on the host.
- **The lookups themselves.** Twice as many page lookups cost CPU time
  on an 8088 even when they hit.

So the instruction counts below are the main explanation for the
DOSBox-X timing, but they are not the only possible cost on real
hardware.

### Instructions executed

These counts come from z16 with a counter on every instruction
(`m2/profile`). Each walkthrough was played with the same seed as
`make test-m2`. Before anything is counted, `m2/profile/run` checks
that both games were played through as `make test-m2` requires:
- z16 exited with status 0;
- every `# expect:` phrase, including the maximum score, is there;
- the port's transcript is the original's except for the release line.

| Walkthrough | Original | Port | Ratio |
|---|---|---|---|
| Zork I | 682,923 | 1,086,266 | 1.59 |
| Zork II | 602,885 | 965,705 | 1.60 |
| Zork III | 392,227 | 626,120 | 1.60 |

That ratio matches the measured slowdown. The ports run the same game
logic, but each step takes more Z-machine instructions.

### Where the extra instructions come from

The shares below are of the extra instructions, port minus original.
They are estimates, and they don't overlap: `analyse.py` counts each of
the port's executed instructions in one of them at most.

| Cause | Zork I | Zork II | Zork III |
|---|---|---|---|
| Counter tests compiled as three instructions | 30% | 29% | 31% |
| Loop exits that need an extra jump | 14% | 14% | 14% |
| The translator's run-time helpers | 33% | 35% | 37% |
| The rest | 23% | 22% | 17% |

**How each row is counted.**
- **Helpers:** every instruction run inside the helper routines.
- **Counter tests:** only outside the helpers. The pattern must use one
  variable throughout (`inc` then `jg`, or `dec` then `jl`, with the
  push of that variable between). All three instructions must have run
  equally often; any that didn't would be reported and left out (none
  were).
- **Loop exits:** only outside the helpers, and only the exact pattern
  below.
- **The rest:** a net figure, the extra total less the three estimates.
  It includes the port's other extra jumps (18,461, 13,061 and 6,997
  more than the original's), which are not attributed to any pattern.
  The original contains none of the counter or loop-exit patterns.

**Counter tests.** ZILCH compiles `<IGRTR? CTR .MAX>` and
`<DLESS? CNT 0>` to one `inc_chk` or `dec_chk` instruction. zil2inf
translates them to `++CTR > MAX` and `--CNT < 0`, and Inform 6 compiles
each of those to three instructions: `inc`, `push`, `jg` (or `dec`,
`push`, `jl`).

**Loop exits.** ZILCH ends a `REPEAT` whose last statement is an exit
test with one branch back to the top. zil2inf writes
`while (true) { ...; if (cond) rtrue; }`, which Inform compiles to a
branch over the return followed by a `jump` back. What is counted is
exactly that `jump`: a backward jump right after a return, where the
instruction before the return branches to the jump.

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
transcript as it is (`make test-m2`).

The first two changes would remove about 44% of the extra
instructions, and the third part of the helpers' 33–37%. Together that
is roughly half. It would bring the ports from about 1.6 to about 1.3
times the originals' instruction count. This is an estimate from the
counts above, not a measurement. Instructions also differ in cost, so
the time saved need not be in the same proportion.

1. **Counter tests:** translate `IGRTR?` and `DLESS?` in tests to
   Inform's `@inc_chk` and `@dec_chk`. This would remove about 30% of
   the extra instructions.
2. **Loop exits:** shape `REPEAT` loops so that the exit test is the
   branch back to the top. This would remove about 14%.
3. **Properties:** use `@get_prop_addr` (and `@get_prop`) directly when
   the property is a constant that needs none of `ZGETPT`'s special
   cases (an exit, `ADJECTIVE` or `GLOBAL`, a property numbered 64 or
   above). This would remove part of the helpers' share.
4. **Dictionary bytes:** look a word's bytes up without a division in
   `ZWORD_INDEX`. This is smaller.

## Reproducing the counts

    make test-m2-profile    # also part of make test-m2

This runs the fixtures for the decoder, the analyser and its report
(`test_profile.py`), then `m2/profile/run build/m2-profile`, which:
1. Builds z16 from the pinned source with `z16-count.patch`. That z16
   counts the instructions run at each address and writes the counts
   to `$Z16_PROF`, ending with a total counted on its own. If it cannot
   write the file, it says so on standard error.
2. Compiles each port again with `inform6 -k`, for its routine names,
   and checks that the story is the same bytes as `build/m2`'s.
3. Plays each walkthrough with the original and with the port, and
   checks that both were played through (above).
4. Runs `analyse.py`, with its decoder `zdis.py`. It refuses an
   incomplete profile or counts that don't add up, and stops on any
   address that isn't a V3 instruction. It prints the totals, the
   opcodes, the busiest routines and the estimates above.

`run` creates its output directory new each time. It removes an
existing one only if it made it, and refuses anything else.
