#!/bin/sh
# zork123 hardware test, on another machine (Linux, macOS, any POSIX sh):
# with OUT\ copied back into this directory, run
#     sh CHECK.SH
# It compares each transcript in OUT/M2 and OUT/ORIG with EXP/ byte for
# byte (cmp), and reports each session's time from its .TIM file (the
# DOS TIME before and after it), their sum, the whole run's time, and
# the M2/original ratios when both were run (TEST BOTH).
# Exit status: 0 every transcript there passed, 1 one failed or none
# was found.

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

# elapsed FILE: seconds from the first time to the second, across
# midnight; empty if the file has not both
elapsed() {
    [ -f "$1" ] || return 0
    dos_times "$1" | awk 'NR == 1 { a = $1 } NR == 2 { b = $1 }
        END { if (NR >= 2) { d = b - a; if (d < 0) d += 86400; printf "%.2f\n", d } }'
}

for d in M2 ORIG; do
    [ -d "OUT/$d" ] || continue
    ran=1
    echo "== $d"
    sum=0
    for s in $sessions; do
        out=OUT/$d/$s.TXT exp=EXP/$d/$s.TXT
        if [ ! -f "$out" ]; then
            r="FAIL, no transcript"; fail=1
        elif cmp -s "$out" "$exp"; then
            r=PASS
        else
            r="FAIL, differs from $exp"; fail=1
        fi
        t=$(elapsed "OUT/$d/$s.TIM")
        if [ -n "$t" ]; then
            sum=$(awk -v a="$sum" -v b="$t" 'BEGIN { printf "%.2f", a + b }')
            eval "time_${d}_$s=$t"
            printf '  %s  %-28s %9.2f s\n' "$s" "$r" "$t"
        else
            printf '  %s  %-28s %9s\n' "$s" "$r" "no time"
        fi
    done
    all=$(elapsed "OUT/$d/ALL.TIM")
    eval "sum_$d=$sum all_$d=$all"
    printf '  sessions together %25.2f s\n' "$sum"
    [ -n "$all" ] && printf '  whole run (ALL.TIM, with the batch file) %3.2f s\n' "$all"
    if [ -f "OUT/$d/RESULT.TXT" ]; then
        echo "  on DOS: $(tr -d '\r' < "OUT/$d/RESULT.TXT" | grep '^RESULT:' | head -1)"
    fi
done

if [ -d OUT/M2 ] && [ -d OUT/ORIG ]; then
    echo "== M2 / ORIG time"
    for s in $sessions; do
        eval "a=\${time_M2_$s:-} b=\${time_ORIG_$s:-}"
        if [ -n "$a" ] && [ -n "$b" ]; then
            awk -v s="$s" -v a="$a" -v b="$b" 'BEGIN {
                if (b > 0) printf "  %s  %9.2f s / %9.2f s = %5.2f\n", s, a, b, a / b
                else printf "  %s  %9.2f s / %9.2f s\n", s, a, b }'
        fi
    done
    awk -v a="$sum_M2" -v b="$sum_ORIG" 'BEGIN {
        if (b > 0) printf "  all  %9.2f s / %9.2f s = %5.2f\n", a, b, a / b }'
fi

if [ "$ran" = 0 ]; then
    echo "no OUT/M2 or OUT/ORIG here: copy OUT from the DOS machine first" >&2
    exit 1
fi
if [ "$fail" = 0 ]; then echo "CHECK: PASS"; else echo "CHECK: FAIL"; fi
exit $fail
