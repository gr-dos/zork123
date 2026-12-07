#!/bin/sh
#
# DOS tests of the release ZIP with the released z16.exe
# (scripts/fetch-z16 exe) under DOSBox-X, as an 8086. The ZIP is
# unpacked as the games root C:\GAMES, Z16.EXE is in C:\DOS on the PATH,
# as on GR-DOS (gr-dos/gr-dos#133), and every name is 8.3.
#
#   walkthroughs  each game in tests/walkthroughs played to its ending,
#                 z16 -s SEED on C:\GAMES\ZORK123\ZORKN.Z3: z16's exit
#                 status (0: the game ended), every "# expect:" phrase
#                 (the winning text and the maximum score), and the
#                 transcript, CR LF made LF, has the SHA-256 the host
#                 walkthroughs record in tests/transcripts.sha256
#   launchers     ZORK1, ZORK2 and ZORK3 run from C:\GAMES: the game's
#                 own opening (release and serial), a command, QUIT, and
#                 the current directory afterwards is C:\GAMES again
#   relocated     the whole games root moved to D:\X\PLAY, another
#                 drive and depth, in a second session with no C:\GAMES
#                 at all, and the launchers run there: the same,
#                 returning to D:\X\PLAY
#   missing       ZORK1 run from C:\, which holds no ZORK123: its message,
#                 no game, and the directory is still C:\
#
# A batch file's own standard input cannot be redirected in DOS, so each
# launcher runs as COMMAND /C ZORKN <IN >OUT: the shell's handles, and so
# z16's, are the files. DOS has one current directory per drive for all
# programs, so CD afterwards shows where the launcher left it.
#
# usage: tests/dos.sh Z16.EXE zork123-VERSION.zip
# Environment: DOSBOX (default dosbox-x), KEEP=1 keeps the work directory
# (it is always kept when a check fails), ZORK123_DOS_TIMEOUT (seconds,
# default 1800).

set -u

top=$(cd "$(dirname "$0")/.." && pwd)
exe=$1
zip=$2
DOSBOX=${DOSBOX:-dosbox-x}
command -v "$DOSBOX" >/dev/null || { echo "$DOSBOX not found" >&2; exit 2; }
[ -f "$exe" ] || { echo "$exe not found" >&2; exit 2; }
[ -f "$zip" ] || { echo "$zip not found" >&2; exit 2; }

work=$(mktemp -d "${TMPDIR:-/tmp}/zork123-dos.XXXXXX")
pass=0
fail=0
LC_ALL=C
export LC_ALL

ok()     { pass=$((pass + 1)); echo "ok: $*"; }
not_ok() { fail=$((fail + 1)); echo "not ok: $*"; }
crlf()   { sed 's/$/\r/'; }
# file NAME: the DOS file NAME on drive C (DOSBox-X may change its case)
file()   { ls "$work/C/"* 2>/dev/null | grep -ix "$work/C/$1" | head -1; }

c=$work/C
mkdir -p "$c/DOS" "$c/GAMES" "$work/D/X"
cp "$exe" "$c/DOS/Z16.EXE"
unzip -q "$zip" -d "$c/GAMES"
cp -R "$c/GAMES" "$work/D/X/PLAY"          # the games root, moved whole
: > "$c/EMPTY.TXT"

# rc.bat N: the exit status as RN.TXT ("if errorlevel N echo >file"
# would open the file even when false in the DOSBox-X shell)
crlf > "$c/RC.BAT" <<'EOS'
@echo off
if errorlevel 4 goto rc4
if errorlevel 3 goto rc3
if errorlevel 2 goto rc2
if errorlevel 1 goto rc1
echo rc0 >c:\r%1.txt
goto end
:rc1
echo rc1 >c:\r%1.txt
goto end
:rc2
echo rc2 >c:\r%1.txt
goto end
:rc3
echo rc3 >c:\r%1.txt
goto end
:rc4
echo rc4 >c:\r%1.txt
:end
EOS

# A short session, the same whatever the random seed.
printf 'look\nquit\ny\n' | crlf > "$c/SHORT.IN"

{
    echo '@echo off'
    echo 'PATH C:\DOS;Z:\'
    # walkthroughs
    echo 'cd \GAMES\ZORK123'
    for n in 1 2 3; do
        w=$top/tests/walkthroughs/zork$n.txt
        seed=$(sed -n 's/^# seed: *//p' "$w")
        grep -v '^#' "$w" | crlf > "$c/ZORK$n.IN"
        echo "z16 -s $seed ZORK$n.Z3 <C:\\ZORK$n.IN >C:\\O$n.TXT"
        echo "call C:\\RC $n"
    done
    # launchers, in place
    echo 'cd \GAMES'
    for n in 1 2 3; do
        echo "command /c ZORK$n <C:\\SHORT.IN >C:\\L$n.TXT"
        echo "cd >C:\\LD$n.TXT"
    done
    # missing: run from a directory with no ZORK123
    echo 'cd \'
    echo 'command /c \GAMES\ZORK1 <C:\EMPTY.TXT >C:\X1.TXT'
    echo 'cd >C:\XD1.TXT'
    # the batch file ran to its end
    echo 'echo done >C:\DONE1.TXT'
} | crlf > "$c/RUN.BAT"

# the relocated games root, with C:\GAMES gone
{
    echo '@echo off'
    echo 'PATH C:\DOS;Z:\'
    echo 'd:'
    echo 'cd \X\PLAY'
    for n in 1 2 3; do
        echo "command /c ZORK$n <C:\\SHORT.IN >C:\\M$n.TXT"
        echo "cd >C:\\MD$n.TXT"
    done
    echo 'c:'
    echo 'echo done >C:\DONE2.TXT'
} | crlf > "$c/MOVED.BAT"

# dosbox BATCH N: run C:\BATCH; DOSBox-X itself must succeed (a crash,
# or the timeout, status 124, fails even if the files are there), and
# the batch file must reach its end (C:\DONEN.TXT)
dosbox() {
    SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=dummy timeout "${ZORK123_DOS_TIMEOUT:-1800}" \
        "$DOSBOX" -defaultconf -silent -nogui -nomenu \
        -set "dosbox machine=cga" -set "cpu cputype=8086" \
        -set "cpu core=normal" -set "cpu cycles=max" \
        -c "mount c \"$c\"" -c "mount d \"$work/D\"" -c "c:" -c "$1" -c "exit" \
        > "$work/dosbox$2.log" 2>&1
    dosbox_rc=$?
    if [ "$dosbox_rc" = 0 ]; then
        ok "$DOSBOX ($1) exited 0"
    else
        case $dosbox_rc in
        124) not_ok "$DOSBOX ($1) timed out" ;;
        *)   not_ok "$DOSBOX ($1) exited $dosbox_rc" ;;
        esac
        echo "    last lines of $work/dosbox$2.log:"
        tail -20 "$work/dosbox$2.log" | sed 's/^/    /'
    fi
    if [ -n "$(file "DONE$2.TXT")" ]; then ok "$1 ran to its end"
    else not_ok "$1 did not run to its end"; fi
}

dosbox RUN.BAT 1
mv "$c/GAMES" "$work/GAMES.away"
dosbox MOVED.BAT 2

# text NAME: DOS file NAME on C, CR LF made LF (empty if missing)
text() { f=$(file "$1"); [ -n "$f" ] && tr -d '\r' < "$f"; }
has()  { if text "$1" | grep -qF -- "$2"; then ok "$3: '$2'"; else not_ok "$3: no '$2'"; fi; }
lacks() { if text "$1" | grep -qF -- "$2"; then not_ok "$3: '$2'"; else ok "$3: no '$2'"; fi; }
cwd()  { got=$(text "$1"); if [ "$got" = "$2" ]; then ok "$3: back in $2"; else not_ok "$3: in '$got', not $2"; fi; }

# walkthroughs
: > "$work/transcripts.sha256"
for n in 1 2 3; do
    name=zork$n
    w=$top/tests/walkthroughs/$name.txt
    rc=$(text "R$n.TXT" | tr -d ' ' | sed 's/^rc//')
    if [ "$rc" = 0 ]; then ok "$name: Z16.EXE: the game ended (exit 0)"
    else not_ok "$name: Z16.EXE exit status '${rc:-none}'"; fi
    sed -n 's/^# expect: *//p' "$w" > "$work/$name.expect"
    while IFS= read -r phrase; do
        has "O$n.TXT" "$phrase" "$name: Z16.EXE"
    done < "$work/$name.expect"
    text "O$n.TXT" > "$work/$name.out"
    (cd "$work" && sha256sum "$name.out" >> transcripts.sha256)
done
if cmp -s "$work/transcripts.sha256" "$top/tests/transcripts.sha256"; then
    ok "DOS transcripts are the host transcripts (tests/transcripts.sha256)"
else
    not_ok "DOS transcripts differ from tests/transcripts.sha256:"
    diff "$top/tests/transcripts.sha256" "$work/transcripts.sha256"
fi

# launchers, in place and relocated
grep -v '^#' "$top/stories.lock" | while read -r name repo commit path size sha release serial rest; do
    [ -n "$name" ] && echo "${name#zork} $release $serial"
done > "$work/releases"
while read -r n release serial; do
    for where in "L C:\\GAMES" "M D:\\X\\PLAY"; do
        f=${where%% *}
        dir=${where#* }
        label="ZORK$n.BAT in $dir"
        has "$f$n.TXT" "Release $release / Serial number $serial" "$label"
        has "$f$n.TXT" "Do you wish to leave the game?" "$label"
        cwd "${f}D$n.TXT" "$dir" "$label"
    done
done < "$work/releases"

# missing
has X1.TXT "ZORK123\\ZORK1.Z3 not found." "ZORK1.BAT from C:\\"
lacks X1.TXT "Release 119" "ZORK1.BAT from C:\\"
cwd XD1.TXT 'C:\' "ZORK1.BAT from C:\\"

echo "DOS tests: $pass passed, $fail failed"
if [ "$fail" -ne 0 ] || [ "${KEEP:-0}" = 1 ]; then
    echo "work directory: $work"
else
    rm -rf "$work"
fi
[ "$fail" -eq 0 ]
