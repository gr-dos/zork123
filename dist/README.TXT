zork123 @VERSION@: the original Zork I, II and III
===================================================

ZORK1.Z3   Zork I: The Great Underground Empire  (release 119 / 880429)
ZORK2.Z3   Zork II: The Wizard of Frobozz        (release 63 / 860811)
ZORK3.Z3   Zork III: The Dungeon Master          (release 25 / 860811)

These are Infocom's original compiled Version 3 Z-machine story files,
unchanged, as published by Microsoft under the MIT license in the
historicalsource/zork1, zork2 and zork3 repositories on GitHub. They
are data, not programs: play them with a Z-machine interpreter.

Playing with z16
----------------

z16 (github.com/gr-dos/z16) is a Z-machine interpreter for 16-bit DOS
and GR-DOS, on an 8088 or better. The package is a games root: this
directory, ZORK123, and beside it the launchers ZORK1.BAT, ZORK2.BAT and
ZORK3.BAT. With Z16.EXE on the PATH (on GR-DOS it is in C:\DOS), go to
the directory that holds them, C:\GAMES on GR-DOS, and type

    ZORK1

(or ZORK2, ZORK3). The launcher changes into ZORK123, runs Z16 on the
story, and changes back when the game ends. It uses only relative
paths, so the whole games root can be moved or copied anywhere, as long
as the launchers stay beside ZORK123. Without the launchers, from this
directory:

    Z16 ZORK1.Z3

The game is played full screen; type commands at the > prompt. SAVE and
RESTORE ask for a file name. To end, type QUIT. Any other interpreter
for V3 stories (Frotz, for example) plays them as well.

Files
-----

In ZORK123, with the three story files:

README.TXT    this file
LICENSE.TXT   Microsoft's MIT license, for the story files
ZORK123.LIC   zork123's MIT license, for the launchers and the packaging
PROVENAN.TXT  where each file comes from: repository, commit, path,
              release, serial, checksum and SHA-256

Beside ZORK123: ZORK1.BAT, ZORK2.BAT, ZORK3.BAT, the launchers.

No interpreter is included in this package.

Zork is a registered trademark of its owner. The MIT license covers
the story files; it grants no rights to the trademark. zork123 is not
affiliated with or endorsed by Microsoft or Activision.

Built from github.com/gr-dos/zork123, version @VERSION@.
