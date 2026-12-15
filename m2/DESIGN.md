# M2: Zork I–III from ZIL to Inform 6 (V3)

The ports translate Infocom's own ZIL source of each game into Inform 6
and compile it to a Version 3 story with the pinned upstream Inform 6
compiler alone. There is no Inform library, PunyInform, ZILF or .NET.
Each port keeps Infocom's parser, vocabulary, syntax tables, world model
and clock, translated routine by routine. The goal is a story that plays
exactly as the original does, parser quirks and random numbers included.
It is not meant to be the same bytes.

    make m2         # build/m2/zork1.z3, zork2.z3, zork3.z3
    make test-m2    # each port against its original, transcript by transcript

## The pipeline

| Step | Tool | Output |
|---|---|---|
| The pinned source, checked against `sources.lock` | `scripts/check-sources` | `reference/zil/GAME` |
| Copied and patched where it differs from the released story (below) | `patch`, `m2/patches/GAME.patch` | `build/m2/src/GAME` |
| Objects and flags numbered as the original story numbers them | `scripts/zil-order` | `build/m2/GAME.order` |
| Translated | `scripts/zil2inf` | `build/m2/GAME.inf` |
| Compiled | Inform 6.44 (`scripts/fetch-inform6`) | `build/m2/GAME.z3` |

`reference/zil` holds only the files a build reads: the main file and
the files it inserts, Infocom's abbreviations (`GAMEfreq.xzap`), and the
upstream `LICENSE` and `README.md`. They come from Microsoft's
MIT-licensed `historicalsource` repositories at the same commits as the
stories in `stories.lock`. `make check-upstream` downloads them again
and compares them. Every generated `.inf` starts with the source's
license.

Inform 6 is fetched by commit (`973a81b`, tag v6.44) with git and built
with `cc *.c`, natively, in a few seconds. It is used unmodified. The
settings each `.inf` needs are in its `!%` header lines: `-v3`, `-~S`,
no symbol table, 96 abbreviations.

A port's identity is its own: release `M2_RELEASE` (1), and as serial
number the date of `SOURCE_DATE_EPOCH` (the commit that last changed
`VERSION`). The same tree therefore builds the same bytes. The original
releases are not touched: `reference/` and the M1 package are unchanged.

## Inventory

What each game's source uses, as the translator reads it:

| | Zork I | Zork II | Zork III |
|---|---|---|---|
| Source files | 10 | 10 | 10 |
| Objects (rooms) | 250 (110) | 251 (86) | 228 (89) |
| Flags | 32 | 32 | 31 |
| Directions | 13 | 14 | 14 |
| Other properties | 16 | 15 | 16 |
| Globals / constants | 151 / 101 | 164 / 91 | 199 / 82 |
| Routines | 440 | 439 | 469 |
| Syntaxes / verbs | 267 / 135 | 269 / 135 | 267 / 135 |
| Dictionary words | 684 | 689 | 601 |
| Port's size (original's) | 107008 (86838) | 111104 (92524) | 105984 (87984) |

The ZIL the translator handles: `ROUTINE` with `"OPTIONAL"`/`"AUX"`;
`COND`, `REPEAT`, `PROG`/`BIND`, `RETURN`, `AGAIN` (including
routine-level `AGAIN`); `AND`/`OR` as values; every Z-machine operation
the games use; `TABLE`/`LTABLE`/`PTABLE`/`ITABLE` with `BYTE`,
`LENGTH` and `LEXV`; `OBJECT`/`ROOM` with exits (`TO`, `PER`, `IF ...
IS OPEN`, `IF global`, `SORRY`); `SYNTAX` with `FIND` and location
bits; `SYNONYM`/`BUZZ`/`ADJ-SYNONYM`/`PREP-SYNONYM`; `DIRECTIONS`;
`PROPDEF`; `REDEFINE`; compile-time `COND` and `GASSIGNED?` (with
`ZILCH` and `PREDGEN` assigned, as in Infocom's builds); Infocom's
macros (`TELL`, `VERB?`, `PRSO?`, `PROB`, `ENABLE`, `BSET` and the
rest); and macros that only build forms from their arguments (Zork
III's `N-S` and `E-W`). Anything else is an error, not a guess.

## Version 3 constraints

None of them is a blocker for any of the three games. These are the
constraints, and how the ports meet them:

- **255 objects, and Inform makes 4 classes first.** A port's objects
  are numbered 5 to 4 + n. Zork II, at 251 objects, uses all 255. Each
  `.inf` checks the numbering it assumed with `#Iftrue … Message
  fatalerror`.
- **31 common properties, 1–3 Inform's.** `SYNONYM` is Inform's `name`
  (property 1). The directions take the highest numbers, as ZILCH gave
  them (NORTH = 31 downward), because the parser puts a direction's
  property number in PRSO and code compares it. That leaves 28 for the
  rest: Zork I and II have one property too many, and Zork III two.
  They become individual properties (`ADVFCN`; and `STRENGTH` in Zork
  III), chosen from those the code never takes the address of.
  `GETP` of one goes through `ZGETP`.
- **32 attributes.** Each game has 31 or 32 flags, numbered as in the
  original.
- **128 KB story.** The ports are 104–109 KB with Infocom's
  abbreviations and no symbol table (without them, Zork I was 4858
  bytes over).
- **3 arguments per call.** No call in the games passes more; the
  translator checks.
- **The dictionary is static, words are 6 Z-characters.** The words'
  parser data (part of speech and values) cannot be in Inform's
  dictionary entries. It is in a table, `WORD_DATA`, copied at start
  into a table read with `ZWORD_BYTE`, where the code reads it with
  `GETB`. Words are keyed by their V3 truncation, so `NORTHE` and
  `NORTHEAST` are one word, as in ZILCH.
- **Version 3 has no way to tell how many arguments a routine was
  given.** ZILCH stored an optional argument's default in the routine
  header; Inform's locals start at 0. Calls in the code pass the
  defaults. For a routine called indirectly (an `ACTION`, from a
  table), the routine itself sets a 0 argument to its default. The
  translator proves that no call passes a value that could be 0 there.
  An exit's `PER` routine with defaults is called through a wrapper
  that passes them (Zork III's `MIRIN` is also called with `<>`).

## Faithful to the original: what the translator keeps

- **Object and flag numbers.** `PERFORM` compares PRSO (a direction's
  property number) with `IT` and `NOT-HERE-OBJECT`'s object numbers, so
  numbering decides behaviour. ZILCH numbered objects in MDL hash
  order, which the source does not give. So `scripts/zil-order` matches
  the source's objects to the original story's object table. It
  matches by short name, synonyms, how many flags each has (counted by
  how common each flag is) and, iterated, parents and exit targets;
  when two objects still look alike, by the order of their routines. It
  then matches flags to the attributes by which objects start with
  them, using the FIND flags of the original's syntax tables. Flags
  that start on exactly the same objects are numbered from the highest,
  as ZILCH did. Checked against ZILCH's own output for Zork II and III
  (their `.zap` files): every object and flag matches, except seven
  groups of Zork III objects with identical definitions (the mirror
  maze rooms, two cell doors), where any order plays the same.
- **The object tree.** ZILCH made each object the first child of its
  parent, in definition order. `ZINIT_TREE` does the same at start
  with `move`, so `FIRST?`/`NEXT?` visit objects in the original's
  order (sibling chains are not monotonic in object number, so Inform's
  declarations cannot express them).
- **Evaluation order.** ZIL evaluates operands left to right; Inform
  evaluates call arguments and most operands right to left. The
  translator moves operands with side effects into temporaries, in
  ZIL's order, where the order could matter.
- **Values of statements.** A statement form in a value position
  returns true, a `COND` without a match is false, and a clause with no
  body is its test's value, as in ZILCH.
- **Parser tables.** `VERBS`, `ACTIONS`, `PREACTIONS`, `PREPOSITIONS`
  and the syntax entries have ZILCH's layout and numbering: `ACT?`/`A?`
  /`PR?`/`B?` counting down from 255, syntaxes in reverse source order,
  a word's parts of speech in ZILCH's order with its first part's `P1?`
  bits.
- **Exits, `ADJECTIVE` and `GLOBAL`.** These are byte properties in
  ZILCH's layout. Zork III's `ENTER` is a property, not a direction,
  but ZILCH made its values exits, and so does the translator.
- **Strings.** `|` is a new line, a source line break is a space, and
  a tab stays a tab.

## Where the port differs from ZILCH's story

None of these changes what a player sees:

- **Property numbers other than directions.** These are in Inform's
  declaration order, not ZILCH's. The games only walk property tables
  to find exits, and stop at `LOW-DIRECTION`.
- **The bytes.** The code is Inform's. It is about 20 KB larger, and
  it includes Inform's run-time error messages, which are never
  printed.
- **Strings ZILCH kept but nothing uses.** For example, Zork II's first
  `DUMMY` table, replaced by `REDEFINE`.

## Source drift

The pinned source is not exactly the source of the released stories.
`scripts/zstrings` lists every text a story can print. Comparing the
original's texts with the port's finds:

- **Zork I (release 119):** three messages have one space after a
  sentence where the source has two.
- **Zork II (release 63):** no differences.
- **Zork III (release 25):** two words the source corrects after
  release 25 ("suprisingly", "disappear"). The repository's `.zap`
  files, ZILCH's output for release 25, have the release's text.

`m2/patches` restores the release's text in each case. Nothing else
differs.

## Verification

`make test-m2` plays each walkthrough (`tests/walkthroughs`) and each
save session (`tests/saves`) with the original story and with the port,
each run in an empty directory of its own:

- **With the pinned z16:** each port must win its game with the
  maximum score, and its transcript must be the original's in every
  line except the one naming the release.
- **With dfrotz:** the random numbers differ, so the games take other
  turns (Zork I dies on the way). The two transcripts must still be the
  same. CI requires dfrotz (`M2_REQUIRE_DFROTZ=1`); locally it is used
  when installed.
- **Save, restore and restart:** each session saves, changes the game,
  restores, restarts and restores again (into the object tree and word
  data the port sets up at the start), with a failed restore, OOPS and
  AGAIN. Each save and restore must succeed, under both interpreters.
- **A clean end:** under z16, exit status 0 and nothing on standard
  error; under dfrotz, exit status 0 and nothing but its `EOT` at the end
  of the input. Original and port alike.

It also runs:

- **Translator fixtures** (`tests/zil2inf`, `make test-zil2inf`): small
  ZIL programs whose output is written by hand from ZIL's semantics.
  They cover left-to-right evaluation with side effects, AND and OR
  stopping early and giving their values, optional arguments (left out,
  0, defaults of 0 before other defaults, expressions, APPLY), nested
  REPEAT with RETURN and AGAIN, COND used for its value, and table
  layouts. Others must be refused with zil2inf's own error: ASSIGNED?,
  unknown routines, more than 3 arguments, an empty table, a 0 passed by
  APPLY where a default would be taken, and more than 32 flags.
- **The build** (`tests/m2-build.sh`, `make test-m2-build`), in a copy of
  the tree. The cached compiler is built again when its program is not
  the one `build/inform6/inform6.manifest` records, or the commit, C
  compiler, its version or CFLAGS differ. A patch added, changed or
  removed makes its game again, and only that one. M2_RELEASE or
  SOURCE_DATE_EPOCH changed makes every game again, with the new
  release or serial number. Make sees these through stamps whose
  contents are the patch's SHA-256 and the release and serial number.
- **Reproducibility** (`make test-m2-repro`): the ports made again in
  another directory, with a compiler fetched and built there, must be
  the same bytes.

Under DOS the ports play their sessions as on the host: in DOSBox-X,
and on a NuXT (an NEC V20). They are about 1.5 times slower than the
originals. See [PERFORMANCE.md](PERFORMANCE.md) for the results, the
measurements and the analysis. The ports are not in the release ZIP.
