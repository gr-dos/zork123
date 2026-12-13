#!/bin/sh
#
# M2 differential tests: play each game's session with its original story
# (reference/) and with its port (build/m2), with the same interpreter and
# seed, each in an empty directory of its own, and compare the transcripts.
#
# The sessions:
#   tests/walkthroughs/zorkN.txt  the complete game. With z16 (the pinned
#       host build, as tests/walk.sh) the port must win: every "# expect:"
#       phrase. With dfrotz (whose random numbers differ from z16's, so
#       the game takes other turns and need not be won) only the
#       transcripts are compared.
#   tests/saves/zorkN.txt  save, change the game, restore, restart and
#       restore again (into the objects and words the port puts in place
#       at the start), a failed restore, OOPS and AGAIN after a restore.
#       Each of the "# saved:" number of saves and restores must succeed
#       (a line ending "Ok."), with either interpreter.
#
# For every session, original and port alike must end cleanly: z16 with
# exit status 0 (the game ended; 3 is a fatal error) and nothing on
# standard error; dfrotz with exit status 0 and on standard error nothing
# but the "EOT" it reports when the input runs out. The port must end
# the way the original does, name its release as often (once more for
# each restart), never the original's release, and its transcript must be
# the original's but for the line naming the release and serial number.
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
case $interp in /*) ;; */*) interp=$(pwd)/$interp ;; esac

work=$(mktemp -d "${TMPDIR:-/tmp}/zork123-m2.XXXXXX")
pass=0
fail=0
LC_ALL=C
export LC_ALL

ok()     { pass=$((pass + 1)); echo "ok: $*"; }
not_ok() { fail=$((fail + 1)); echo "not ok: $*"; }

play() {    # STORY SEED IN DIR: in DIR (made empty), DIR/out, DIR/err, DIR/rc
    mkdir "$4"
    case $kind in
    z16)    (cd "$4" && "$interp" -s "$2" "$1" < "$3" > out 2> err) ;;
    dfrotz) (cd "$4" && "$interp" -q -m -w 80 -s "$2" "$1" < "$3" > out 2> err) ;;
    esac
    echo $? > "$4/rc"
}

# a clean end (see above), else what was wrong
clean_end() {   # DIR
    rc=$(cat "$1/rc")
    err=$(grep -v '^[[:space:]]*$' "$1/err")
    if [ "$rc" != 0 ]; then echo "exit status $rc: $(head -3 "$1/err")"; return 1; fi
    case $kind,$err in
    z16,|dfrotz,|dfrotz,EOT) return 0 ;;
    *) echo "on standard error: $(echo "$err" | head -3)"; return 1 ;;
    esac
}

# the one line that names the story's release must differ; the rest not
release_line='^Release [0-9]* / Serial number [0-9]*$'

session() {     # FILE LABEL
    name=$(basename "$1" .txt)
    what="$name $2 ($kind)"
    d=$work/$2/$name
    mkdir -p "$d"
    seed=$(sed -n 's/^# seed: *//p' "$1")
    grep -v '^#' "$1" > "$d/in"
    play "$top/reference/$name.z3" "$seed" "$d/in" "$d/orig"
    play "$ports/$name.z3" "$seed" "$d/in" "$d/port"
    for v in orig port; do
        if why=$(clean_end "$d/$v"); then ok "$what: the $v ends cleanly"
        else not_ok "$what: the $v does not end cleanly: $why"; fi
    done
    if [ "$(cat "$d/orig/rc")" = "$(cat "$d/port/rc")" ] && cmp -s "$d/orig/err" "$d/port/err"; then
        ok "$what: the port ends as the original does"
    else
        not_ok "$what: the port exits $(cat "$d/port/rc"), the original $(cat "$d/orig/rc"), or their standard errors differ"
    fi
    if [ $2 = walkthrough ] && [ $kind = z16 ]; then
        sed -n 's/^# expect: *//p' "$1" > "$d/expect"
        while IFS= read -r phrase; do
            if grep -qF -- "$phrase" "$d/port/out"; then ok "$what: '$phrase'"
            else not_ok "$what: no '$phrase'"; fi
        done < "$d/expect"
    fi
    saved=$(sed -n 's/^# saved: *//p' "$1")
    if [ -n "$saved" ]; then
        for v in orig port; do
            n=$(grep -c 'Ok\.$' "$d/$v/out")
            if [ "$n" = "$saved" ]; then ok "$what: the $v saved and restored $saved times"
            else not_ok "$what: the $v saved and restored $n times, not $saved"; fi
        done
    fi
    o=$(grep -c "$release_line" "$d/orig/out")
    p=$(grep -c "$release_line" "$d/port/out")
    if [ "$o" -ge 1 ] && [ "$o" = "$p" ]; then
        ok "$what: the release is named $o time(s) in each"
    else
        not_ok "$what: the release is named $o time(s) by the original, $p by the port"
    fi
    if grep -q "$release_line" "$d/port/out" &&
       ! grep "$release_line" "$d/port/out" | grep -qxF -f - "$d/orig/out"; then
        ok "$what: the port's release is not the original's"
    else
        not_ok "$what: the port names the original's release"
    fi
    sed "s|$release_line|Release|" "$d/orig/out" > "$d/orig.n"
    sed "s|$release_line|Release|" "$d/port/out" > "$d/port.n"
    if cmp -s "$d/orig.n" "$d/port.n"; then
        ok "$what: the transcripts are the same ($(wc -l < "$d/orig/out") lines)"
    else
        not_ok "$what: the transcripts differ:"
        diff "$d/orig.n" "$d/port.n" | head -20
    fi
}

for w in "$top"/tests/walkthroughs/zork*.txt; do session "$w" walkthrough; done
for s in "$top"/tests/saves/zork*.txt; do session "$s" saves; done

echo "M2 differential tests ($kind): $pass passed, $fail failed"
if [ "$fail" -ne 0 ] || [ "${KEEP:-0}" = 1 ]; then
    echo "work directory: $work"
else
    rm -rf "$work"
fi
[ "$fail" -eq 0 ]
