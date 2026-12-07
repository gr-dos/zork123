#!/bin/sh
#
# DOS walkthroughs: play each game in tests/walkthroughs to its ending
# with the released z16.exe (scripts/fetch-z16 exe) under DOSBox-X, as
# an 8086, with the package's own ZORK1.Z3, ZORK2.Z3 and ZORK3.Z3 and
# 8.3 names throughout, as on GR-DOS.
#
# For each game, checks z16's exit status (0: the game ended), every
# "# expect:" phrase (the winning text and the maximum score), and that
# the DOS transcript, with its CR LF line ends made LF, has the SHA-256
# the host walkthroughs record in tests/transcripts.sha256: the DOS
# program plays exactly the game the host build does.
#
# usage: tests/dos.sh Z16.EXE STORYDIR
# Environment: DOSBOX (default dosbox-x), KEEP=1 keeps the work directory
# (it is always kept when a check fails), ZORK123_DOS_TIMEOUT (seconds,
# default 1800).

set -u

top=$(cd "$(dirname "$0")/.." && pwd)
exe=$1
stories=$(cd "$2" && pwd)
DOSBOX=${DOSBOX:-dosbox-x}
command -v "$DOSBOX" >/dev/null || { echo "$DOSBOX not found" >&2; exit 2; }
[ -f "$exe" ] || { echo "$exe not found" >&2; exit 2; }

work=$(mktemp -d "${TMPDIR:-/tmp}/zork123-dos.XXXXXX")
pass=0
fail=0
LC_ALL=C
export LC_ALL

ok()     { pass=$((pass + 1)); echo "ok: $*"; }
not_ok() { fail=$((fail + 1)); echo "not ok: $*"; }

cp "$exe" "$work/Z16.EXE"
cp "$stories"/ZORK1.Z3 "$stories"/ZORK2.Z3 "$stories"/ZORK3.Z3 "$work/"

# rc.bat N: z16's exit status as RN.TXT ("if errorlevel N echo >file"
# would open the file even when false in the DOSBox-X shell)
cat > "$work/RC.BAT" <<'EOS'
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
sed -i 's/$/\r/' "$work/RC.BAT"

printf '@echo off\r\n' > "$work/RUN.BAT"
for n in 1 2 3; do
    w=$top/tests/walkthroughs/zork$n.txt
    seed=$(sed -n 's/^# seed: *//p' "$w")
    grep -v '^#' "$w" | sed 's/$/\r/' > "$work/ZORK$n.IN"
    printf 'z16 -s %s ZORK%s.Z3 <ZORK%s.IN >O%s.TXT\r\ncall rc %s\r\n' \
        "$seed" "$n" "$n" "$n" "$n" >> "$work/RUN.BAT"
done
# the batch file ran to its end
printf 'echo done >c:\\done.txt\r\n' >> "$work/RUN.BAT"

# DOSBox-X itself must succeed: a crash, or the timeout (status 124),
# fails the run even if the games' files are there
SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=dummy timeout "${ZORK123_DOS_TIMEOUT:-1800}" \
    "$DOSBOX" -defaultconf -silent -nogui -nomenu \
    -set "dosbox machine=cga" -set "cpu cputype=8086" \
    -set "cpu core=normal" -set "cpu cycles=max" \
    -c "mount c \"$work\"" -c "c:" -c "RUN.BAT" -c "exit" \
    > "$work/dosbox.log" 2>&1
dosbox_rc=$?
if [ "$dosbox_rc" = 0 ]; then
    ok "$DOSBOX exited 0"
else
    case $dosbox_rc in
    124) not_ok "$DOSBOX timed out" ;;
    *)   not_ok "$DOSBOX exited $dosbox_rc" ;;
    esac
    echo "    last lines of $work/dosbox.log:"
    tail -20 "$work/dosbox.log" | sed 's/^/    /'
fi
if ls "$work"/[Dd][Oo][Nn][Ee].[Tt][Xx][Tt] >/dev/null 2>&1; then
    ok "RUN.BAT ran to its end"
else
    not_ok "RUN.BAT did not run to its end"
fi

: > "$work/transcripts.sha256"
for n in 1 2 3; do
    name=zork$n
    w=$top/tests/walkthroughs/$name.txt
    out=$(ls "$work"/[Oo]$n.[Tt][Xx][Tt] 2>/dev/null | head -1)
    rcf=$(ls "$work"/[Rr]$n.[Tt][Xx][Tt] 2>/dev/null | head -1)
    rc=$(tr -d ' \r' < "${rcf:-/dev/null}" 2>/dev/null | sed 's/^rc//')
    if [ "$rc" = 0 ]; then ok "$name: Z16.EXE: the game ended (exit 0)"
    else not_ok "$name: Z16.EXE exit status '${rc:-none}'"; fi
    [ -n "$out" ] || { not_ok "$name: no transcript"; continue; }
    tr -d '\r' < "$out" > "$work/$name.out"
    sed -n 's/^# expect: *//p' "$w" > "$work/$name.expect"
    while IFS= read -r phrase; do
        if grep -qF -- "$phrase" "$work/$name.out"; then ok "$name: Z16.EXE: '$phrase'"
        else not_ok "$name: Z16.EXE: no '$phrase'"; fi
    done < "$work/$name.expect"
    (cd "$work" && sha256sum "$name.out" >> transcripts.sha256)
done
if cmp -s "$work/transcripts.sha256" "$top/tests/transcripts.sha256"; then
    ok "DOS transcripts are the host transcripts (tests/transcripts.sha256)"
else
    not_ok "DOS transcripts differ from tests/transcripts.sha256:"
    diff "$top/tests/transcripts.sha256" "$work/transcripts.sha256"
fi

echo "DOS walkthroughs: $pass passed, $fail failed"
if [ "$fail" -ne 0 ] || [ "${KEEP:-0}" = 1 ]; then
    echo "work directory: $work"
else
    rm -rf "$work"
fi
[ "$fail" -eq 0 ]
