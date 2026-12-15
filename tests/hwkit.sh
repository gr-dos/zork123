#!/bin/sh
#
# The hardware test kit (make hwkit, scripts/mkhwkit), without hardware:
#
#   files     exactly the kit's files, every name 8.3 in upper case,
#             CR LF in every text file but CHECK.SH (LF, a shell
#             script), SHA256.TXT matches, BIN\ELn.COM are the five
#             bytes that exit with n
#   README    filled in: no placeholder left, the ports' release and
#             serial number, the full SHA-256 of Z16.EXE and each port
#   EXP       each session names the port's release in EXP\M2 and
#             never in EXP\ORIG
#   CHECK.SH  OUT copied from EXP passes; a changed byte, a missing
#             transcript or no OUT at all fails; DOS TIME output in
#             several formats, across midnight, gives the right times
#             and the M2/ORIG ratios
#   DOS       (with DOSBOX, default dosbox-x, if installed; required
#             with HWKIT_REQUIRE_DOS=1) TEST.BAT under DOSBox-X, an 8086,
#             on a copy of the kit whose walkthroughs are cut short:
#             TEST BOTH with an FC that always agrees gives PASS and
#             ERRORLEVEL 0 and the transcripts CHECK.SH passes, with
#             save files left in RUN\ beforehand; with no FC, NOT
#             VERIFIED and 2; with an FC that always differs, FAIL and
#             1; with a broken story, FAIL (z16's exit status) and 1;
#             TEST with no argument, ERRORLEVEL 1 and no OUT. DOSBox-X has no FC, so
#             fake ones (BIN\EL0.COM, BIN\EL1.COM) stand in for it.
#
# usage: tests/hwkit.sh KIT Z16HOST RELEASE SERIAL
# Environment: DOSBOX, HWKIT_REQUIRE_DOS=1, KEEP=1 keeps the work
# directory (it is always kept when a check fails).

set -u

top=$(cd "$(dirname "$0")/.." && pwd)
kit=$(cd "$1" && pwd)
z16=$2
case $z16 in /*) ;; *) z16=$PWD/$z16 ;; esac
release=$3
serial=$4
DOSBOX=${DOSBOX:-dosbox-x}

work=$(mktemp -d "${TMPDIR:-/tmp}/zork123-hwkit.XXXXXX")
pass=0
fail=0
LC_ALL=C
export LC_ALL
cr=$(printf '\r')

ok()     { pass=$((pass + 1)); echo "ok: $*"; }
not_ok() { fail=$((fail + 1)); echo "not ok: $*"; }
check()  { what=$1; shift; if "$@"; then ok "$what"; else not_ok "$what"; fi; }

# ---- files
expected='BIN/EL0.COM BIN/EL1.COM BIN/EL2.COM BIN/ENTER.TXT CHECK.SH
EXP/M2/S1.TXT EXP/M2/S2.TXT EXP/M2/S3.TXT EXP/M2/W1.TXT EXP/M2/W2.TXT EXP/M2/W3.TXT
EXP/ORIG/S1.TXT EXP/ORIG/S2.TXT EXP/ORIG/S3.TXT EXP/ORIG/W1.TXT EXP/ORIG/W2.TXT EXP/ORIG/W3.TXT
IN/S1.IN IN/S2.IN IN/S3.IN IN/W1.IN IN/W2.IN IN/W3.IN
M2/ZORK1.Z3 M2/ZORK2.Z3 M2/ZORK3.Z3 ORIG/ZORK1.Z3 ORIG/ZORK2.Z3 ORIG/ZORK3.Z3
README.TXT SHA256.TXT TEST.BAT Z16.EXE ZORK123.ZIP'
have=$(cd "$kit" && find . -type f | sed 's|^\./||' | sort | tr '\n' ' ')
want=$(echo $expected | tr ' ' '\n' | sort | tr '\n' ' ')
check "the kit has exactly its files" [ "$have" = "$want" ]
bad=$(cd "$kit" && find . -mindepth 1 | sed 's|^\./||' | tr '/' '\n' |
      grep -Ev '^[A-Z0-9_]{1,8}(\.[A-Z0-9_]{1,3})?$' || true)
check "every name is 8.3, upper case${bad:+ (not: $bad)}" [ -z "$bad" ]

lf_only() { tr -d '\n' < "$1" | grep -q "$cr" && return 1; return 0; }
crlf_all() { [ -s "$1" ] && ! grep -qv "$cr\$" "$1"; }
for f in README.TXT TEST.BAT SHA256.TXT BIN/ENTER.TXT IN/W1.IN IN/S3.IN EXP/M2/W1.TXT EXP/ORIG/S2.TXT; do
    check "$f: every line ends CR LF" crlf_all "$kit/$f"
done
check "CHECK.SH: LF line ends, no CR" lf_only "$kit/CHECK.SH"
check "SHA256.TXT matches every file" \
    sh -c "cd '$kit' && tr -d '\r' < SHA256.TXT | sha256sum -c --quiet >/dev/null 2>&1"
listed=$(tr -d '\r' < "$kit/SHA256.TXT" | wc -l)
check "SHA256.TXT lists the other $(($(echo $expected | wc -w) - 1)) files" \
    [ "$listed" -eq $(($(echo $expected | wc -w) - 1)) ]
for n in 0 1 2; do
    check "BIN/EL$n.COM: mov ax,4C0$n; int 21h" \
        [ "$(od -An -tx1 "$kit/BIN/EL$n.COM" | tr -d ' \n')" = "b80${n}4ccd21" ]
done

# ---- README
readme=$(tr -d '\r' < "$kit/README.TXT")
check "README.TXT: no placeholder left" sh -c "! printf '%s' \"\$1\" | grep -q '@[A-Z_]*@'" - "$readme"
check "README.TXT: release $release, serial $serial" \
    sh -c "printf '%s\n' \"\$1\" | grep -q 'Release $release / Serial number $serial\$'" - "$readme"
z16sha=$(sha256sum "$kit/Z16.EXE" | cut -c1-64)
check "README.TXT: the full SHA-256 of Z16.EXE" \
    sh -c "printf '%s\n' \"\$1\" | grep -qx '  $z16sha'" - "$readme"
for n in 1 2 3; do
    s=$(sha256sum "$kit/M2/ZORK$n.Z3" | cut -c1-64)
    check "README.TXT: the SHA-256 of M2/ZORK$n.Z3" \
        sh -c "printf '%s\n' \"\$1\" | grep -qx '  $s ZORK$n'" - "$readme"
done

# ---- EXP: the release line in every session
for s in W1 W2 W3 S1 S2 S3; do
    check "EXP/M2/$s.TXT names release $release, serial $serial" \
        grep -q "^Release $release / Serial number $serial$cr\$" "$kit/EXP/M2/$s.TXT"
    check "EXP/ORIG/$s.TXT does not" \
        sh -c "! grep -q '^Release $release / Serial number $serial' '$kit/EXP/ORIG/$s.TXT'"
done

# ---- CHECK.SH
# chk NAME: a copy of the kit, as it is, in $work/NAME
chk() { rm -rf "$work/$1" && cp -R "$kit" "$work/$1"; }
# tim FILE TIME...: a .TIM file as DOS TIME writes it, one per TIME
tim() {
    f=$1; shift; : > "$f"
    for t in "$@"; do printf 'Current time is %s\r\nEnter new time: \r\n' "$t" >> "$f"; done
}
# passed NAME DIR: OUT/DIR in $work/NAME as a run that passed: EXP's
# transcripts and a RESULT.TXT that says so
passed() {
    mkdir -p "$work/$1/OUT"
    cp -R "$work/$1/EXP/$2" "$work/$1/OUT/"
    { echo "zork123 hardware test: $2"
      for s in W1 W2 W3 S1 S2 S3; do echo "$s: PASS"; done
      echo "RESULT: PASS"; } | sed 's/$/\r/' > "$work/$1/OUT/$2/RESULT.TXT"
}
# checksh NAME: CHECK.SH in $work/NAME; its output in $out, status in $rc
checksh() { out=$(cd "$work/$1" && sh CHECK.SH 2>&1); rc=$?; echo "$out" > "$work/$1.out"; }
has() { printf '%s\n' "$out" | grep -q -- "$1"; }

chk c1
passed c1 M2
passed c1 ORIG
# times: 24-hour, across midnight, a/p and am/pm 12-hour, DOSBox-X's
tim "$work/c1/OUT/M2/W1.TIM" '23:59:50.00' ' 0:00:10.50'     # 20.50
tim "$work/c1/OUT/M2/W2.TIM" ' 9:00:00.00a' ' 1:00:00.00p'   # 14400.00
tim "$work/c1/OUT/M2/W3.TIM" '12:00:00.00am' '12:00:30.00am' # 30.00
tim "$work/c1/OUT/ORIG/W1.TIM" '10:00:00.00' '10:00:10.25'   # 10.25
tim "$work/c1/OUT/ORIG/W2.TIM" '11:59:59.00a' '12:00:01.00p' # 2.00
printf 'Current time: 8:18:06.97pm\r\nType ...\r\nCurrent time: 8:18:16.97pm\r\n' > "$work/c1/OUT/ORIG/W3.TIM"  # 10.00
tim "$work/c1/OUT/M2/ALL.TIM" '10:00:00.00' '10:30:00.00' '10:30:05.00'
checksh c1
check "CHECK.SH: OUT the same as EXP passes (exit 0)" [ $rc = 0 ]
check "CHECK.SH: says PASS for every session" [ "$(printf '%s\n' "$out" | grep -c ' PASS ')" = 12 ]
check "CHECK.SH: 24-hour times across midnight (20.50 s)" has 'W1  PASS  *20.50 s'
check "CHECK.SH: a/p 12-hour times (14400.00 s)" has 'W2  PASS  *14400.00 s'
check "CHECK.SH: 12 am (30.00 s)" has 'W3  PASS  *30.00 s'
check "CHECK.SH: 11:59 am to 12:00 pm (2.00 s)" has 'W2  PASS  *2.00 s'
check "CHECK.SH: DOSBox-X's format (10.00 s)" has 'W3  PASS  *10.00 s'
check "CHECK.SH: a session with no .TIM has no time" has 'S1  PASS  *no time'
check "CHECK.SH: the M2/ORIG ratio of W1 (2.00)" has 'W1  *20.50 s /  *10.25 s =  *2.00'
check "CHECK.SH: a sum of 3 of 6 times is labelled partial" has 'partial: 3 of 6 sessions passed with a time, together 14450.50 s'
check "CHECK.SH: no overall ratio with times missing" has 'all  no ratio'
check "CHECK.SH: no ratio for a session without times" has 'S1  no ratio'
check "CHECK.SH: play time from ALL.TIM (1800.00 s)" has 'play, the six sessions and TEST.BAT (ALL.TIM)  *1800.00 s'
check "CHECK.SH: whole run with comparisons from ALL.TIM (1805.00 s)" has 'whole run, with the comparisons (ALL.TIM)  *1805.00 s'
check "CHECK.SH: no play or whole-run time without ALL.TIM (ORIG)" \
    [ "$(printf '%s\n' "$out" | grep -c 'ALL.TIM')" = 2 ]

# every session timed in both: the overall ratio; then one fails
chk c4
passed c4 M2
passed c4 ORIG
for s in W1 W2 W3 S1 S2 S3; do
    tim "$work/c4/OUT/M2/$s.TIM" '10:00:00.00' '10:00:15.00'
    tim "$work/c4/OUT/ORIG/$s.TIM" '10:00:00.00' '10:00:10.00'
done
checksh c4
check "CHECK.SH: all six times: the sum (90.00 s)" has 'six sessions together  *90.00 s'
check "CHECK.SH: all six in both: the overall ratio (1.50)" has 'all  *90.00 s /  *60.00 s =  *1.50'
printf 'x' >> "$work/c4/OUT/M2/W2.TXT"
checksh c4
check "CHECK.SH: a failed session's time is shown as no benchmark" has 'W2  FAIL, differs.*15.00 s (failed: no benchmark)'
check "CHECK.SH: and left out of the sum" has 'partial: 5 of 6 sessions passed with a time, together 75.00 s'
check "CHECK.SH: and of its ratio" has 'W2  no ratio'
check "CHECK.SH: and of the overall ratio" has 'all  no ratio'

# failures
chk c2
passed c2 M2
printf 'x' >> "$work/c2/OUT/M2/S2.TXT"
rm "$work/c2/OUT/M2/W3.TXT"
checksh c2
check "CHECK.SH: a changed transcript fails (exit 1)" [ $rc = 1 ]
check "CHECK.SH: names the changed one" has 'S2  FAIL, differs'
check "CHECK.SH: names the missing one" has 'W3  FAIL, no transcript'
chk c3
checksh c3
check "CHECK.SH: no OUT fails (exit 1)" [ $rc = 1 ]

# z16 failed on DOS, but the transcript matches: still FAIL
chk c5
passed c5 M2
sed -i 's/^S2: PASS\r$/S2: FAIL, Z16 EXIT STATUS NOT 0\r/; s/^RESULT: PASS\r$/RESULT: FAIL\r/' "$work/c5/OUT/M2/RESULT.TXT"
checksh c5
check "CHECK.SH: a z16 failure on DOS fails, transcript or not (exit 1)" [ $rc = 1 ]
check "CHECK.SH: names it" has 'S2  FAIL, z16 failed on DOS'
check "CHECK.SH: the other sessions still pass" [ "$(printf '%s\n' "$out" | grep -c ' PASS ')" = 5 ]
# no RESULT.TXT, or one that did not reach its end: exit statuses unknown
chk c6
passed c6 M2
rm "$work/c6/OUT/M2/RESULT.TXT"
checksh c6
check "CHECK.SH: no RESULT.TXT fails (exit 1)" [ $rc = 1 ]
check "CHECK.SH: says z16's exit statuses are unknown" has "no RESULT.TXT, so z16's exit statuses"
chk c7
passed c7 M2
sed -i '/^RESULT:/d' "$work/c7/OUT/M2/RESULT.TXT"
checksh c7
check "CHECK.SH: a RESULT.TXT with no RESULT line fails (exit 1)" [ $rc = 1 ]
check "CHECK.SH: says TEST.BAT did not reach its end" has 'did not reach its end'
# NOT VERIFIED on DOS (no FC), transcripts the same: the host compare decides
chk c8
passed c8 M2
sed -i 's/: PASS\r$/: NOT VERIFIED, FC GAVE NO RESULT (OUT\\M2\\x.FC)\r/; s/^RESULT: PASS\r$/RESULT: NOT VERIFIED (compare OUT on another machine, README.txt)\r/' "$work/c8/OUT/M2/RESULT.TXT"
checksh c8
check "CHECK.SH: NOT VERIFIED on DOS, the same transcripts: PASS (exit 0)" [ $rc = 0 ]

# ---- DOS
dos=0
if command -v "$DOSBOX" >/dev/null 2>&1; then
    dos=1
elif [ "${HWKIT_REQUIRE_DOS:-}" = 1 ]; then
    not_ok "no $DOSBOX, and HWKIT_REQUIRE_DOS=1"
else
    echo "skip: no $DOSBOX, so TEST.BAT is not run"
fi

# short NAME: a copy of the kit whose walkthroughs are their first 30
# commands, with EXP made again for them as mkhwkit makes it
short() {
    chk "$1"
    k=$work/$1
    for n in 1 2 3; do
        head -n 30 "$k/IN/W$n.IN" > "$k/IN/W$n.tmp" && mv "$k/IN/W$n.tmp" "$k/IN/W$n.IN"
        seed=$(sed -n 's/^# seed: *//p' "$top/tests/walkthroughs/zork$n.txt")
        for d in M2 ORIG; do
            rm -rf "$work/run" && mkdir -p "$work/run/RUN" && cp -R "$k/M2" "$k/ORIG" "$work/run/"
            (cd "$work/run/RUN" && "$z16" -s "$seed" "../$d/ZORK$n.Z3") < "$k/IN/W$n.IN" |
                python3 -I -c 'import sys; d = sys.stdin.buffer.read(); sys.stdout.buffer.write(d.replace(b"\r\n", b"\n").replace(b"\n", b"\r\n"))' > "$k/EXP/$d/W$n.TXT"
        done
    done
    rm -rf "$work/run"
}

# dos NAME COMMAND: TEST.BAT in $work/NAME under DOSBox-X; ERRORLEVEL
# afterwards in EL.TXT
dos() {
    printf '@ECHO OFF\r\nCALL %s\r\nIF ERRORLEVEL 3 GOTO E3\r\nIF ERRORLEVEL 2 GOTO E2\r\nIF ERRORLEVEL 1 GOTO E1\r\nECHO 0>EL.TXT\r\nGOTO X\r\n:E3\r\nECHO 3>EL.TXT\r\nGOTO X\r\n:E2\r\nECHO 2>EL.TXT\r\nGOTO X\r\n:E1\r\nECHO 1>EL.TXT\r\n:X\r\n' "$2" > "$work/$1/GO.BAT"
    SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=dummy timeout "${ZORK123_DOS_TIMEOUT:-1800}" \
        "$DOSBOX" -defaultconf -silent -nogui -nomenu \
        -set "dosbox machine=cga" -set "cpu cputype=8086" \
        -set "cpu core=normal" -set "cpu cycles=max" \
        -c "mount c \"$work/$1\"" -c "c:" -c "GO.BAT" -c "exit" \
        > "$work/$1.log" 2>&1 || not_ok "$DOSBOX ($1: $2) exited $?"
}
# dosfile NAME PATH: a file in $work/NAME, whatever case DOSBox-X gave it
dosfile() { find "$work/$1" -ipath "$work/$1/$2" | head -1; }
el() { f=$(dosfile "$1" EL.TXT); [ -n "$f" ] && tr -d '\r\n ' < "$f"; }
result() { f=$(dosfile "$1" "OUT/$2/RESULT.TXT"); [ -n "$f" ] && tr -d '\r' < "$f"; }

if [ $dos = 1 ]; then
    # an FC that always agrees: TEST.BAT's PASS; CHECK.SH compares for real
    short d1
    cp "$work/d1/BIN/EL0.COM" "$work/d1/FC.COM"
    mkdir -p "$work/d1/RUN"
    printf 'stale\r\n' > "$work/d1/RUN/A.SAV"
    printf 'stale\r\n' > "$work/d1/RUN/MISSING.SAV"
    dos d1 'TEST BOTH'
    check "DOS, FC agrees: TEST BOTH exits 0" [ "$(el d1)" = 0 ]
    for d in M2 ORIG; do
        r=$(result d1 $d)
        check "DOS, FC agrees: OUT\\$d\\RESULT.TXT says PASS" sh -c "printf '%s\n' \"\$1\" | grep -qx 'RESULT: PASS'" - "$r"
        check "DOS, FC agrees: six sessions PASS in $d" [ "$(printf '%s\n' "$r" | grep -c '^[WS][123]: PASS$')" = 6 ]
        for s in W1 W2 W3 S1 S2 S3; do
            t=$(dosfile d1 "OUT/$d/$s.TIM")
            check "DOS: OUT\\$d\\$s.TIM has two times" \
                [ -n "$t" ] && [ "$(grep -c '[0-9]:[0-9][0-9]:[0-9][0-9]' "$t")" = 2 ]
        done
    done
    for d in M2 ORIG; do
        t=$(dosfile d1 "OUT/$d/ALL.TIM")
        check "DOS: OUT\\$d\\ALL.TIM has three times (start, end of play, end of comparisons)" \
            [ -n "$t" ] && [ "$(grep -c '[0-9]:[0-9][0-9]:[0-9][0-9]' "$t")" = 3 ]
    done
    checksh d1
    check "DOS: every transcript is EXP's byte for byte, stale saves in RUN\\ or not (CHECK.SH)" [ $rc = 0 ]
    check "DOS: CHECK.SH reports the overall M2/ORIG ratio" has '^  all .* = '
    check "DOS: CHECK.SH reads RESULT.TXT" has 'on DOS: RESULT: PASS'
    check "DOS: CHECK.SH reports play and whole-run times" has 'whole run, with the comparisons'

    # no FC: NOT VERIFIED
    short d2
    dos d2 'TEST M2'
    r=$(result d2 M2)
    check "DOS, no FC: TEST M2 exits 2" [ "$(el d2)" = 2 ]
    check "DOS, no FC: RESULT: NOT VERIFIED" sh -c "printf '%s\n' \"\$1\" | grep -q '^RESULT: NOT VERIFIED'" - "$r"
    check "DOS, no FC: each session NOT VERIFIED" [ "$(printf '%s\n' "$r" | grep -c '^[WS][123]: NOT VERIFIED')" = 6 ]
    check "DOS, no FC: never PASS" sh -c "! printf '%s\n' \"\$1\" | grep -q 'PASS'" - "$r"
    checksh d2
    check "DOS, no FC: CHECK.SH compares on the host and passes" [ $rc = 0 ]

    # an FC that always differs: FAIL
    short d3
    cp "$work/d3/BIN/EL1.COM" "$work/d3/FC.COM"
    dos d3 'TEST ORIG'
    r=$(result d3 ORIG)
    check "DOS, FC differs: TEST ORIG exits 1" [ "$(el d3)" = 1 ]
    check "DOS, FC differs: RESULT: FAIL" sh -c "printf '%s\n' \"\$1\" | grep -qx 'RESULT: FAIL'" - "$r"
    check "DOS, FC differs: each session FAIL, DIFFERS" [ "$(printf '%s\n' "$r" | grep -c '^[WS][123]: FAIL, DIFFERS')" = 6 ]

    # a story z16 cannot load: FAIL on z16's exit status, FC or no FC
    short d4
    cp "$work/d4/BIN/EL0.COM" "$work/d4/FC.COM"
    printf 'not a story' > "$work/d4/M2/ZORK3.Z3"
    dos d4 'TEST M2'
    r=$(result d4 M2)
    check "DOS, broken story: TEST M2 exits 1" [ "$(el d4)" = 1 ]
    check "DOS, broken story: W3 and S3 FAIL on z16's exit status" \
        [ "$(printf '%s\n' "$r" | grep -c '^[WS]3: FAIL, Z16 EXIT STATUS NOT 0')" = 2 ]
    check "DOS, broken story: RESULT: FAIL" sh -c "printf '%s\n' \"\$1\" | grep -qx 'RESULT: FAIL'" - "$r"
    checksh d4
    check "DOS, broken story: CHECK.SH fails W3 on z16's exit status" has 'W3  FAIL, z16 failed on DOS'

    # no argument: the usage, nothing run
    chk d5
    dos d5 'TEST'
    check "DOS: TEST with no argument exits 1" [ "$(el d5)" = 1 ]
    check "DOS: and runs nothing (no OUT)" [ -z "$(dosfile d5 OUT)" ]
fi

echo "$pass passed, $fail failed"
if [ "$fail" -ne 0 ] || [ "${KEEP:-}" = 1 ]; then
    echo "work directory kept: $work"
else
    rm -rf "$work"
fi
[ "$fail" -eq 0 ]
