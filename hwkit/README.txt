ZORK123 HARDWARE TEST
=====================

What this is
------------
The M2 ports: Zork I, II and III compiled from Infocom's ZIL source with
Inform 6 (gr-dos/zork123 #2). They have not
been played on real hardware yet. Each port should play exactly as its
original does; only the release line differs:

    Release @RELEASE@ / Serial number @SERIAL@

On Linux, with z16's host build and dfrotz, and under DOSBox-X (an
8086 with CGA), every port session below gave the expected transcript
byte for byte, including save, restore and restart.

Files
-----
  TEST.BAT      runs every session and compares it with EXP\ (below)
  Z16.EXE       z16 @Z16_VERSION@, the pinned release (SHA-256 @Z16_SHA@...)
  M2\ZORKn.Z3   the ports, built from commit @COMMIT@
  ORIG\ZORKn.Z3 the original stories (Zork I r119, II r63, III r25)
  IN\Wn.IN      the walkthroughs: the whole game to the maximum score
  IN\Sn.IN      save sessions: save, play on, restore, restart,
                restore again, a failed restore, OOPS and AGAIN
  EXP\M2\       the transcripts the ports must give (z16, same seeds)
  EXP\ORIG\     the same for the originals
  ZORK123.ZIP   the zork123 @VERSION@ package (optional, part D)
  SHA256.TXT    the SHA-256 of every file here

SHA-256 of the ports:
@PORT_SHA@

Setup
-----
Copy this whole directory to the test machine, for example as C:\ZTEST,
and run everything from inside it (TEST.BAT uses relative paths). It
needs about 200 KB free for OUT\ and the save files.

Note the machine: CPU and speed, DOS version, free conventional memory
(MEM or CHKDSK), video card, and the disk (floppy, hard disk, CF).


CHECKLIST
=========

A. Automated sessions: TEST M2
------------------------------
[ ] Run TEST M2. It plays six sessions with output going to OUT\M2,
    so the screen stays quiet while each one runs.
    Timing: in DOSBox-X at roughly 4.77 MHz XT speed, the first 100
    Zork I commands took 221 s with the original and 333 s with the
    port: the ports are about 1.5 times slower. On an XT, expect the
    Zork I walkthrough to take about 25 minutes and the whole run over an
    hour; a 286 or faster takes a fraction of that.
[ ] OUT\M2\RESULT.TXT has no "EXIT STATUS NOT 0" line.
[ ] It shows six comparisons with no differences (FC says "no
    differences encountered"), W1 W2 W3 S1 S2 S3.
    If this DOS has no FC ("Bad command or filename"), bring OUT\M2
    back and compare on Linux:
        for f in W1 W2 W3 S1 S2 S3; do cmp OUT/M2/$f.TXT EXP/M2/$f.TXT; done
[ ] If anything differs: run TEST ORIG too. If the originals differ
    from EXP\ORIG in the same way, it is z16 on this machine, not the
    ports. Keep the whole OUT directory either way.
[ ] Times taken (by the clock): W1 ____ W2 ____ W3 ____ S1-S3 ____
    Optional, for comparison: TEST ORIG times W1 ____ W2 ____ W3 ____
[ ] Optional, exact timing: z16's -v prints BIOS ticks (18.2 a second)
    as the last line of the output, for example
        Z16 -v -s 1 M2\ZORK1.Z3 <IN\W1.IN >V1.TXT
        Z16 -v -s 1 ORIG\ZORK1.Z3 <IN\W1.IN >V1O.TXT
    Ticks: port ______ original ______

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
- The notes on the machine (Setup), the ticked checklist and the times.
- OUT\M2\RESULT.TXT, and the whole OUT directory if anything differed.
- Anything odd on screen (a photo helps).
