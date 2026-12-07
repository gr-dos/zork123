#!/bin/sh
#
# Host walkthroughs: play each game in tests/walkthroughs from the start
# to its ending, with the host build of the pinned z16 (make host in
# build/z16/src), in stream mode with the walkthrough's fixed seed.
#
# For each game, checks that z16 exits 0 (the game ended), that every
# "# expect:" phrase is in the transcript (the winning text and the
# maximum score), that a second run gives the same transcript, and that
# the transcript has the SHA-256 recorded in tests/transcripts.sha256.
#
# usage: tests/walk.sh Z16 STORYDIR
#   STORYDIR holds ZORK1.Z3, ZORK2.Z3 and ZORK3.Z3 (build/stage/...)
# Environment: KEEP=1 keeps the work directory; ZORK123_RECORD=1 writes
# tests/transcripts.sha256 from this run instead of checking it.

set -u

top=$(cd "$(dirname "$0")/.." && pwd)
z16=$1
stories=$(cd "$2" && pwd)
[ -x "$z16" ] || { echo "$z16 not found" >&2; exit 2; }

work=$(mktemp -d "${TMPDIR:-/tmp}/zork123-walk.XXXXXX")
pass=0
fail=0
LC_ALL=C
export LC_ALL

ok()     { pass=$((pass + 1)); echo "ok: $*"; }
not_ok() { fail=$((fail + 1)); echo "not ok: $*"; }

: > "$work/transcripts.sha256"
for w in "$top"/tests/walkthroughs/zork*.txt; do
    name=$(basename "$w" .txt)
    story=$stories/$(echo "$name" | tr a-z A-Z).Z3
    seed=$(sed -n 's/^# seed: *//p' "$w")
    grep -v '^#' "$w" > "$work/$name.in"
    for run in 1 2; do
        "$z16" -s "$seed" "$story" < "$work/$name.in" \
            > "$work/$name.$run.out" 2> "$work/$name.$run.err"
        echo $? > "$work/$name.$run.rc"
    done
    rc=$(cat "$work/$name.1.rc")
    if [ "$rc" = 0 ]; then ok "$name: the game ended (exit 0)"
    else not_ok "$name: z16 exited $rc: $(head -3 "$work/$name.1.err")"; fi
    sed -n 's/^# expect: *//p' "$w" > "$work/$name.expect"
    while IFS= read -r phrase; do
        if grep -qF -- "$phrase" "$work/$name.1.out"; then ok "$name: '$phrase'"
        else not_ok "$name: no '$phrase'"; fi
    done < "$work/$name.expect"
    if cmp -s "$work/$name.1.out" "$work/$name.2.out"; then
        ok "$name: a second run gives the same transcript"
    else
        not_ok "$name: the transcript differs between runs"
    fi
    (cd "$work" && cp "$name.1.out" "$name.out" &&
        sha256sum "$name.out" >> transcripts.sha256)
done

if [ "${ZORK123_RECORD:-0}" = 1 ]; then
    cp "$work/transcripts.sha256" "$top/tests/transcripts.sha256"
    echo "recorded tests/transcripts.sha256"
elif cmp -s "$work/transcripts.sha256" "$top/tests/transcripts.sha256"; then
    ok "transcripts match tests/transcripts.sha256"
else
    not_ok "transcripts differ from tests/transcripts.sha256:"
    diff "$top/tests/transcripts.sha256" "$work/transcripts.sha256"
fi

echo "host walkthroughs: $pass passed, $fail failed"
if [ "$fail" -ne 0 ] || [ "${KEEP:-0}" = 1 ]; then
    echo "work directory: $work"
else
    rm -rf "$work"
fi
[ "$fail" -eq 0 ]
