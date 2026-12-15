#!/bin/sh
# zork123 hardware test, on another machine (Linux, macOS, any POSIX sh):
# with OUT\ copied back into this directory, run
#     sh CHECK.SH
# For each of OUT/M2 and OUT/ORIG there, it
# - compares each transcript with EXP/ byte for byte (cmp), whatever FC
#   said on DOS;
# - fails a session whose z16 failed on DOS (RESULT.TXT), even if its
#   transcript matches, and fails a run with no RESULT.TXT or one that did
#   not reach its end, as z16's exit statuses are then unknown;
# - reports each session's time from its .TIM file (DOS TIME before and
#   after it), and from ALL.TIM the six sessions' play and the whole run
#   with the comparisons.
# With both (TEST BOTH) it gives the M2/ORIG ratio of each session that
# passed in both, and of all six only when all twelve passed with times.
# A failed session's time is shown but is no benchmark: it is left out
# of every sum and ratio.
# Exit status: 0 every session there passed, 1 otherwise or no OUT.

cd "$(dirname "$0")" || exit 1
sessions="W1 W2 W3 S1 S2 S3"
fail=0
ran=0

# seconds since midnight from DOS TIME output (the first time in the
# file, or the second with "2"): H:MM:SS[.cc], with a, p, am or pm in
# 12-hour formats
dos_times() {
    tr -d '\r' < "$1" | awk '
    {
        if (!match($0, /[0-9]?[0-9]:[0-9][0-9](:[0-9][0-9]([.,][0-9]+)?)?[ ]*([aApP][mM]?)?/))
            next
        t = substr($0, RSTART, RLENGTH)
        ap = ""
        if (match(t, /[aApP]/)) { ap = tolower(substr(t, RSTART, 1)); t = substr(t, 1, RSTART - 1) }
        gsub(/[ ]/, "", t); gsub(/,/, ".", t)
        n = split(t, f, ":")
        h = f[1] + 0; m = f[2] + 0; s = (n > 2) ? f[3] + 0 : 0
        if (ap == "p" && h < 12) h += 12
        if (ap == "a" && h == 12) h = 0
        printf "%.2f\n", h * 3600 + m * 60 + s
    }'
}

# elapsed FILE [FROM TO]: seconds from the FROM-th time in FILE to the
# TO-th (default 1 and 2), across midnight; empty if it has not both
elapsed() {
    [ -f "$1" ] || return 0
    dos_times "$1" | awk -v i="${2:-1}" -v j="${3:-2}" 'NR == i { a = $1; ha = 1 } NR == j { b = $1; hb = 1 }
        END { if (ha && hb) { d = b - a; if (d < 0) d += 86400; printf "%.2f\n", d } }'
}

add() { awk -v a="$1" -v b="$2" 'BEGIN { printf "%.2f", a + b }'; }

for d in M2 ORIG; do
    [ -d "OUT/$d" ] || continue
    ran=1
    echo "== $d"
    res=OUT/$d/RESULT.TXT
    if [ -f "$res" ]; then
        result=$(tr -d '\r' < "$res")
    else
        result=
    fi
    sum=0 timed=0
    for s in $sessions; do
        out=OUT/$d/$s.TXT exp=EXP/$d/$s.TXT
        ok=0
        if printf '%s\n' "$result" | grep -q "^$s: FAIL, Z16 EXIT STATUS NOT 0"; then
            r="FAIL, z16 failed on DOS"
        elif [ ! -f "$out" ]; then
            r="FAIL, no transcript"
        elif cmp -s "$out" "$exp"; then
            r=PASS ok=1
        else
            r="FAIL, differs from $exp"
        fi
        [ $ok = 1 ] || fail=1
        t=$(elapsed "OUT/$d/$s.TIM")
        if [ -z "$t" ]; then
            printf '  %s  %-34s %9s\n' "$s" "$r" "no time"
        elif [ $ok = 1 ]; then
            sum=$(add "$sum" "$t") timed=$((timed + 1))
            eval "time_${d}_$s=$t"
            printf '  %s  %-34s %9.2f s\n' "$s" "$r" "$t"
        else
            printf '  %s  %-34s %9.2f s (failed: no benchmark)\n' "$s" "$r" "$t"
        fi
    done
    eval "timed_$d=$timed sum_$d=$sum"
    if [ $timed = 6 ]; then
        printf '  six sessions together %25.2f s\n' "$sum"
    else
        printf '  partial: %d of 6 sessions passed with a time, together %.2f s\n' "$timed" "$sum"
    fi
    play=$(elapsed "OUT/$d/ALL.TIM" 1 2)
    whole=$(elapsed "OUT/$d/ALL.TIM" 1 3)
    [ -n "$play" ] && printf '  play, the six sessions and TEST.BAT (ALL.TIM) %9.2f s\n' "$play"
    [ -n "$whole" ] && printf '  whole run, with the comparisons (ALL.TIM) %14.2f s\n' "$whole"
    if [ -z "$result" ]; then
        echo "  FAIL: no RESULT.TXT, so z16's exit statuses on DOS are unknown"
        fail=1
    elif ! printf '%s\n' "$result" | grep -q '^RESULT:'; then
        echo "  FAIL: RESULT.TXT has no RESULT line: TEST.BAT did not reach its end"
        fail=1
    else
        echo "  on DOS: $(printf '%s\n' "$result" | grep '^RESULT:' | head -1)"
    fi
done

if [ -d OUT/M2 ] && [ -d OUT/ORIG ]; then
    echo "== M2 / ORIG time, sessions that passed in both"
    for s in $sessions; do
        eval "a=\${time_M2_$s:-} b=\${time_ORIG_$s:-}"
        if [ -n "$a" ] && [ -n "$b" ]; then
            awk -v s="$s" -v a="$a" -v b="$b" 'BEGIN {
                if (b > 0) printf "  %s  %9.2f s / %9.2f s = %5.2f\n", s, a, b, a / b
                else printf "  %s  %9.2f s / %9.2f s\n", s, a, b }'
        else
            printf '  %s  no ratio\n' "$s"
        fi
    done
    if [ "$timed_M2" = 6 ] && [ "$timed_ORIG" = 6 ]; then
        awk -v a="$sum_M2" -v b="$sum_ORIG" 'BEGIN {
            if (b > 0) printf "  all  %9.2f s / %9.2f s = %5.2f\n", a, b, a / b }'
    else
        echo "  all  no ratio: not all six sessions passed with a time in both"
    fi
fi

if [ "$ran" = 0 ]; then
    echo "no OUT/M2 or OUT/ORIG here: copy OUT from the DOS machine first" >&2
    exit 1
fi
if [ "$fail" = 0 ]; then echo "CHECK: PASS"; else echo "CHECK: FAIL"; fi
exit $fail
