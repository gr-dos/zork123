ZORK123 HARDWARE TEST
=====================

What this is
------------
The M2 ports: Zork I, II and III compiled from Infocom's ZIL source with
Inform 6 (gr-dos/zork123 #2). Each port should play exactly as its
original does; only the release line differs:

    Release @RELEASE@ / Serial number @SERIAL@

On Linux, with z16's host build and dfrotz, and under DOSBox-X (an
8086 with CGA), every port session below gave the expected transcript
byte for byte, including save, restore and restart. On real hardware,
TEST M2 has passed on a NuXT (NEC V20).

Files
-----
  TEST.BAT      plays every session and compares it with EXP\ (below)
  CHECK.SH      on Linux: compares OUT\ with EXP\ and reports the times
  Z16.EXE       z16 @Z16_VERSION@, the pinned release (SHA-256 below)
  M2\ZORKn.Z3   the ports, built from commit @COMMIT@
  ORIG\ZORKn.Z3 the original stories (Zork I r119, II r63, III r25)
  IN\Wn.IN      the walkthroughs: the whole game to the maximum score
  IN\Sn.IN      save sessions: save, play on, restore, restart,
                restore again, a failed restore, OOPS and AGAIN
  EXP\M2\       the transcripts the ports must give (z16, same seeds)
  EXP\ORIG\     the same for the originals
  BIN\ELn.COM   five-byte programs that exit with status n (0, 1, 2),
                for TEST.BAT; BIN\ENTER.TXT answers DOS TIME
  ZORK123.ZIP   the zork123 @VERSION@ package (optional, part D)
  SHA256.TXT    the SHA-256 of every file here

SHA-256 of Z16.EXE:
  @Z16_SHA@
SHA-256 of the ports:
@PORT_SHA@

Setup
-----
Copy this whole directory to the test machine, for example as C:\ZTEST,
and run everything from inside it (TEST.BAT uses relative paths). It
needs about 400 KB free for OUT\ and the save files.

TEST.BAT writes only in OUT\ and RUN\, its own directories. Each
session runs in RUN\, from which A.SAV, B.SAV and MISSING.SAV are
deleted before it starts, so a session never finds an earlier save.

Note the machine: CPU and speed, DOS version, free conventional memory
(MEM or CHKDSK), video card, and the disk (floppy, hard disk, CF).


CHECKLIST
=========

A. Automated sessions: TEST M2, TEST ORIG, TEST BOTH
----------------------------------------------------
TEST M2 plays the ports' six sessions into OUT\M2, TEST ORIG the
originals' into OUT\ORIG, and TEST BOTH one and then the other. The
screen stays quiet while each session runs. In DOSBox-X at roughly
4.77 MHz XT speed the ports took about 1.5 times as long as the
originals: on an XT expect the Zork I walkthrough to take about 25
minutes and TEST M2 over an hour (TEST BOTH nearly twice that); a 286
or faster takes a fraction of that.

[ ] Run TEST BOTH (or TEST M2 if time is short).
[ ] The result for each, in OUT\M2\RESULT.TXT and OUT\ORIG\RESULT.TXT,
    is one of:
      PASS          every session ran (z16 exit status 0) and is the
                    same as EXP\, byte for byte (FC /B)
      FAIL          a session's z16 failed, its transcript is missing,
                    or it differs from EXP\; the line for each session
                    says which, and OUT\M2\Wn.FC has FC's output
      NOT VERIFIED  FC is missing here, or gave no exit status (some
                    older DOS versions): the transcripts are not
                    compared yet; use CHECK.SH (below)
    TEST.BAT also exits with ERRORLEVEL 0, 1 or 2 for these.
[ ] Copy OUT\ back beside CHECK.SH and run, on Linux:
        sh CHECK.SH
    It compares every transcript with cmp, whatever FC said; a
    session whose z16 failed on DOS (RESULT.TXT) fails whatever its
    transcript. It prints each session's time, their sum, the play and
    the whole run, and with TEST BOTH the M2/ORIG ratios (below).
[ ] If a port's session differs from EXP\M2: keep the whole OUT
    directory, and run TEST ORIG if it was not run. If the original's
    same session differs from EXP\ORIG in the same way, the cause is
    probably in what both have in common on this machine (z16, DOS,
    the hardware) rather than in the port, but that does not show the
    port is right: report it either way.

About the times: TEST.BAT runs DOS TIME before and after each session
(OUT\M2\Wn.TIM), and in ALL.TIM at the start, after the six sessions
and after the comparisons, so CHECK.SH reports both the play and the
whole run. A session's time is the whole z16 run, loading the story
included, to the DOS clock's resolution (about 0.06 s); CHECK.SH allows
for one pass of midnight. A session that failed is no benchmark: its
time is shown but left out of the sums and ratios, a sum missing a
session is marked partial, and the overall M2/ORIG ratio needs all six
sessions to have passed with a time in both.
z16's -v prints BIOS ticks instead, but on standard output, where they
would end up in the transcript, so TEST.BAT does not use it. For a
single session by hand, it gives the time of play alone:
        Z16 -v -s 1 M2\ZORK1.Z3 <IN\W1.IN >V1.TXT
    (the last line of V1.TXT; 18.2 ticks a second).

B. Each port by hand (M2\ZORK1.Z3, M2\ZORK2.Z3, M2\ZORK3.Z3)
------------------------------------------------------------
Start with, for example:  Z16 M2\ZORK1.Z3

                                            ZORK1  ZORK2  ZORK3
[ ] Starts; the banner says                  [ ]    [ ]    [ ]
    "Release @RELEASE@ / Serial number @SERIAL@"
[ ] Status line at the top: room name,       [ ]    [ ]    [ ]
    score and moves, updated after each
    move, not scrolled away
[ ] A few moves: text wraps at the edge      [ ]    [ ]    [ ]
    and scrolls below the status line
[ ] VERIFY (type $verify):                   [ ]    [ ]    [ ]
    "The disk is correct."
[ ] SAVE to a file, play on, RESTORE:        [ ]    [ ]    [ ]
    back where it was saved, with the
    same inventory
[ ] SAVE and RESTORE on a floppy (A:SAVE1),  [ ]    [ ]    [ ]
    if the machine has one
[ ] RESTORE a file that is not there:        [ ]    [ ]    [ ]
    fails cleanly, the game goes on
[ ] RESTART (answer Y): the opening again,   [ ]    [ ]    [ ]
    empty-handed
[ ] SCRIPT, a few moves, UNSCRIPT: z16 asks  [ ]    [ ]    [ ]
    for a file name (default ZORKn.TXT) and
    the file has those moves
[ ] QUIT (answer Y): back at the DOS         [ ]    [ ]    [ ]
    prompt, screen and cursor normal
[ ] Response time feels like the original's  [ ]    [ ]    [ ]
    (run ORIG\ZORKn.Z3 for a few of the
    same moves); note any long pauses

C. Memory
---------
The ports keep about 16-17 KB of the story resident where the originals
keep 11-12 KB (and z16 sets aside as much again for undo when memory
allows), so they need a little more free memory.
[ ] If the machine has little memory (256 KB or less), note the free
    memory and check each port starts and plays a few moves.
[ ] Optional, on such a machine: Z16 -c 0 -u 0 M2\ZORK2.Z3 (the least
    memory: no cache, no undo) starts and plays.

D. Optional: the package, ZORK123.ZIP (skip if already done)
------------------------------------------------------------
[ ] Unpack ZORK123.ZIP as a games root (for example C:\GAMES), with
    Z16.EXE on the PATH (for example in C:\DOS).
[ ] From C:\GAMES, ZORK1, ZORK2 and ZORK3 each start their game, and
    QUIT returns to C:\GAMES.
[ ] Moved elsewhere (another directory or drive), the launchers still
    work.

What to send back
-----------------
- The notes on the machine (Setup) and the ticked checklist.
- The whole OUT directory (RESULT.TXT, the .TIM files, and the
  transcripts if anything differed), or CHECK.SH's output.
- Anything odd on screen (a photo helps).
