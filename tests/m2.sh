#!/bin/sh
#
# M2 differential walkthroughs: play each game in tests/walkthroughs with
# its original story (reference/) and with its port (build/m2), with the
# same interpreter and seed, and compare the transcripts.
#
# With z16 (the pinned host build, as tests/walk.sh): each port must end
# its game (exit 0) with every "# expect:" phrase, and its transcript must
# be the original's but for the line naming the release and serial
# number. With dfrotz (a second interpreter, whose random numbers differ
# from z16's, so the games take other turns and need not be won), the
# transcripts must likewise be the same.
#
# usage: tests/m2.sh z16|dfrotz INTERPRETER PORTDIR
#   PORTDIR holds zork1.z3, zork2.z3 and zork3.z3 (build/m2)
# Environment: KEEP=1 keeps the work directory.

set -u

top=$(cd "$(dirname "$0")/.." && pwd)
kind=$1
interp=$2
ports=$(cd "$3" && pwd)
case $kind in z16|dfrotz) ;; *) echo "usage: tests/m2.sh z16|dfrotz INTERPRETER PORTDIR" >&2; exit 2 ;; esac
command -v "$interp" > /dev/null 2>&1 || { echo "$interp not found" >&2; exit 2; }

work=$(mktemp -d "${TMPDIR:-/tmp}/zork123-m2.XXXXXX")
pass=0
fail=0
LC_ALL=C
export LC_ALL

ok()     { pass=$((pass + 1)); echo "ok: $*"; }
not_ok() { fail=$((fail + 1)); echo "not ok: $*"; }

play() {    # STORY SEED IN OUT: the transcript, and the exit status in OUT.rc
    case $kind in
    z16)    "$interp" -s "$2" "$1" < "$3" > "$4" 2> "$4.err" ;;
    dfrotz) "$interp" -q -m -w 80 -s "$2" "$1" < "$3" > "$4" 2> "$4.err" ;;
    esac
    echo $? > "$4.rc"
}

# the one line that names the story's release must differ; the rest not
release_line='^Release [0-9]* / Serial number [0-9]*$'

for w in "$top"/tests/walkthroughs/zork*.txt; do
    name=$(basename "$w" .txt)
    seed=$(sed -n 's/^# seed: *//p' "$w")
    grep -v '^#' "$w" > "$work/$name.in"
    play "$top/reference/$name.z3" "$seed" "$work/$name.in" "$work/$name.orig"
    play "$ports/$name.z3" "$seed" "$work/$name.in" "$work/$name.port"
    orc=$(cat "$work/$name.orig.rc")
    prc=$(cat "$work/$name.port.rc")
    if [ "$prc" = "$orc" ]; then ok "$name ($kind): the port exits $prc, as the original does"
    else not_ok "$name ($kind): the port exits $prc, the original $orc: $(head -3 "$work/$name.port.err")"; fi
    if [ $kind = z16 ]; then
        sed -n 's/^# expect: *//p' "$w" > "$work/$name.expect"
        while IFS= read -r phrase; do
            if grep -qF -- "$phrase" "$work/$name.port"; then ok "$name ($kind): '$phrase'"
            else not_ok "$name ($kind): no '$phrase'"; fi
        done < "$work/$name.expect"
    fi
    o=$(grep -c "$release_line" "$work/$name.orig")
    p=$(grep -c "$release_line" "$work/$name.port")
    if [ "$o" -ge 1 ] && [ "$o" = "$p" ]; then
        ok "$name ($kind): the release is named $o time(s) in each"
    else
        not_ok "$name ($kind): the release is named $o time(s) by the original, $p by the port"
    fi
    if grep -q "$release_line" "$work/$name.port" &&
       ! grep "$release_line" "$work/$name.port" | grep -qxF -f - "$work/$name.orig"; then
        ok "$name ($kind): the port's release is not the original's"
    else
        not_ok "$name ($kind): the port names the original's release"
    fi
    sed "s|$release_line|Release|" "$work/$name.orig" > "$work/$name.orig.n"
    sed "s|$release_line|Release|" "$work/$name.port" > "$work/$name.port.n"
    if cmp -s "$work/$name.orig.n" "$work/$name.port.n"; then
        ok "$name ($kind): the transcripts are the same ($(wc -l < "$work/$name.orig") lines)"
    else
        not_ok "$name ($kind): the transcripts differ:"
        diff "$work/$name.orig.n" "$work/$name.port.n" | head -20
    fi
done

echo "M2 differential walkthroughs ($kind): $pass passed, $fail failed"
if [ "$fail" -ne 0 ] || [ "${KEEP:-0}" = 1 ]; then
    echo "work directory: $work"
else
    rm -rf "$work"
fi
[ "$fail" -eq 0 ]
