#!/bin/sh
#
# Translator regression fixtures (tests/zil2inf): small ZIL programs whose
# output is written by hand from ZIL's semantics, not from what zil2inf
# makes of them. Each NAME.zil inserts prelude.zil and has either
#   NAME.out  the exact output of its GO routine: the program must
#             translate, compile with the pinned Inform 6 and print it,
#             ending with exit status 0, under every interpreter given
#   NAME.err  text of the error zil2inf must refuse it with (exit 1,
#             its own message, not a Python traceback)
#
# usage: tests/zil2inf.sh INFORM6 z16|dfrotz=INTERPRETER...
#   e.g. tests/zil2inf.sh build/inform6/inform6 z16=build/z16/.../z16 dfrotz=dfrotz
# Environment: KEEP=1 keeps the work directory.

set -u

top=$(cd "$(dirname "$0")/.." && pwd)
inform6=$1
shift
[ $# -ge 1 ] || { echo "usage: tests/zil2inf.sh INFORM6 z16|dfrotz=INTERPRETER..." >&2; exit 2; }
for i in "$@"; do
    case $i in z16=?*|dfrotz=?*) ;; *) echo "not z16=PATH or dfrotz=PATH: $i" >&2; exit 2 ;; esac
    command -v "${i#*=}" > /dev/null 2>&1 || { echo "${i#*=} not found" >&2; exit 2; }
done

work=$(mktemp -d "${TMPDIR:-/tmp}/zork123-zil2inf.XXXXXX")
pass=0
fail=0
LC_ALL=C
export LC_ALL

ok()     { pass=$((pass + 1)); echo "ok: $*"; }
not_ok() { fail=$((fail + 1)); echo "not ok: $*"; }

for zil in "$top"/tests/zil2inf/*.zil; do
    name=$(basename "$zil" .zil)
    [ "$name" = prelude ] && continue
    exp=${zil%.zil}
    if [ -f "$exp.err" ]; then
        python3 -I "$top/scripts/zil2inf" "$zil" "$work/$name.inf" 2> "$work/$name.err"
        rc=$?
        want=$(cat "$exp.err")
        if [ $rc = 1 ] && grep -q '^zil2inf: ' "$work/$name.err" && grep -qF -- "$want" "$work/$name.err"; then
            ok "$name: refused ($want)"
        else
            not_ok "$name: exit $rc, not refused with '$want': $(tail -1 "$work/$name.err")"
        fi
        continue
    fi
    [ -f "$exp.out" ] || { not_ok "$name: no $name.out or $name.err"; continue; }
    if ! python3 -I "$top/scripts/zil2inf" "$zil" "$work/$name.inf" 2> "$work/$name.err"; then
        not_ok "$name: not translated: $(tail -1 "$work/$name.err")"
        continue
    fi
    if ! "$inform6" -w -e "$work/$name.inf" "$work/$name.z3" > "$work/$name.log" 2>&1 ||
       [ ! -f "$work/$name.z3" ]; then
        not_ok "$name: not compiled: $(grep -m1 Error "$work/$name.log")"
        continue
    fi
    for i in "$@"; do
        kind=${i%%=*}
        interp=${i#*=}
        case $kind in
        z16)    "$interp" -s 1 "$work/$name.z3" < /dev/null > "$work/$name.$kind" 2> "$work/$name.$kind.err" ;;
        dfrotz) "$interp" -q -m -w 80 -s 1 "$work/$name.z3" < /dev/null > "$work/$name.$kind" 2> "$work/$name.$kind.err" ;;
        esac
        rc=$?
        if [ $rc != 0 ] || [ -s "$work/$name.$kind.err" ]; then
            not_ok "$name ($kind): exit $rc: $(head -3 "$work/$name.$kind.err")"
        elif cmp -s "$exp.out" "$work/$name.$kind"; then
            ok "$name ($kind): $(wc -l < "$exp.out") lines as expected"
        else
            not_ok "$name ($kind): the output differs from $name.out:"
            diff "$exp.out" "$work/$name.$kind" | head -20
        fi
    done
done

echo "zil2inf fixtures: $pass passed, $fail failed"
if [ "$fail" -ne 0 ] || [ "${KEEP:-0}" = 1 ]; then
    echo "work directory: $work"
else
    rm -rf "$work"
fi
[ "$fail" -eq 0 ]
