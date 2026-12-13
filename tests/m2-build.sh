#!/bin/sh
#
# The M2 build in a copy of the tree (the working tree's files, without
# build/), offline: what make builds again, and that what it builds is
# right, when something it cannot see by file times changes.
#
#   the compiler  (scripts/fetch-inform6, a copy of INFORM6DIR) built
#                 again when its program was replaced, even by one that
#                 says it is Inform 6.44, when CFLAGS change, and when its
#                 source was changed (restored first); and only then
#   a patch       removed, added or changed: that game made again, with
#                 the source it says; the others left alone
#   the release   M2_RELEASE or SOURCE_DATE_EPOCH changed: every game made
#                 again, naming the new release or serial number
# and each time the setting is put back, the first build's bytes again.
#
# usage: tests/m2-build.sh INFORM6DIR      (build/inform6, already built)
# Environment: KEEP=1 keeps the work directory.

set -u

top=$(cd "$(dirname "$0")/.." && pwd)
[ $# = 1 ] && [ -x "$1/inform6" ] && [ -f "$1/inform6.manifest" ] || {
    echo "usage: tests/m2-build.sh INFORM6DIR (with inform6 built by scripts/fetch-inform6)" >&2; exit 2; }
inform6dir=$(cd "$1" && pwd)

work=$(mktemp -d "${TMPDIR:-/tmp}/zork123-m2-build.XXXXXX")
tree=$work/tree
pass=0
fail=0
LC_ALL=C
export LC_ALL
# offline: the compiler's source is already there
INFORM6_GIT_URL=$work/no-such-repository
export INFORM6_GIT_URL
unset CC CFLAGS M2_RELEASE

ok()     { pass=$((pass + 1)); echo "ok: $*"; }
not_ok() { fail=$((fail + 1)); echo "not ok: $*"; }

sde=${SOURCE_DATE_EPOCH:-$(git -C "$top" log -1 --format=%ct -- VERSION)}
[ -n "$sde" ] || { echo "no SOURCE_DATE_EPOCH" >&2; exit 2; }

mkdir -p "$tree/build"
(cd "$top" && git ls-files -z --cached --others --exclude-standard) |
    (cd "$top" && tar --null -T - -cf -) | tar -C "$tree" -xf -
cp -Rp "$inform6dir" "$tree/build/inform6"

# make m2 in the copy, its output in $work/log; ARGS are make's
build() {
    if make -C "$tree" --no-print-directory SOURCE_DATE_EPOCH="$sde" "$@" m2 > "$work/log" 2>&1; then
        return 0
    fi
    not_ok "make m2 $*: failed:"
    tail -5 "$work/log"
    return 1
}
mark()    { touch "$work/mark"; }
rebuilt() { for g in zork1 zork2 zork3; do [ "$tree/build/m2/$g.z3" -nt "$work/mark" ] && printf '%s ' "$g"; done; }
hashes()  { (cd "$tree/build/m2" && sha256sum zork1.z3 zork2.z3 zork3.z3); }
expect_rebuilt() {   # WHAT GAMES
    r=$(rebuilt)
    if [ "$r" = "$2" ]; then ok "$1: made again: ${2:-nothing}"
    else not_ok "$1: made again: ${r:-nothing}, not ${2:-nothing}"; fi
}
said() { if [ -n "$1" ]; then echo "built again ($1)"; else echo "not built again"; fi; }
expect_built_compiler() {   # WHAT REASON (empty: not built)
    b=$(sed -n 's/^fetch-inform6: building [^ ]* (\(.*\))$/\1/p' "$work/log")
    if [ "$b" = "$2" ]; then ok "$1: the compiler $(said "$2")"
    else not_ok "$1: the compiler $(said "$b"), not $(said "$2")"; fi
}
expect_first() {    # WHAT
    if hashes | cmp -s - "$work/first"; then ok "$1: the first build's bytes again"
    else not_ok "$1: not the first build's bytes:"; hashes | diff "$work/first" -; fi
}
header() {  # GAME: release and serial number of its story
    f=$tree/build/m2/$1.z3
    echo "$(od -An -tu1 -j2 -N2 "$f" | awk '{print $1 * 256 + $2}') $(dd if="$f" bs=1 skip=18 count=6 2>/dev/null)"
}

# ---- the first build, and one with nothing changed
build || exit 1
hashes > "$work/first"
expect_built_compiler "first build" ""
mark
build && expect_rebuilt "nothing changed" "" && expect_built_compiler "nothing changed" ""

# ---- the compiler
prog=$tree/build/inform6/inform6
mv "$prog" "$work/inform6.real"
printf '#!/bin/sh\necho "Inform 6.44 (11th September 2025)"\n' > "$prog"
chmod +x "$prog"
touch -r "$work/inform6.real" "$prog"
mark
build && expect_built_compiler "the compiler replaced" "not the program built" &&
    expect_rebuilt "the compiler replaced" "zork1 zork2 zork3 " && expect_first "the compiler replaced"
if cmp -s "$prog" "$work/inform6.real"; then ok "the compiler replaced: the same program built again"
else not_ok "the compiler replaced: another program built"; fi
mark
build CFLAGS=-O1 && expect_built_compiler "CFLAGS=-O1" "built from or with something else" &&
    expect_first "CFLAGS=-O1"
if grep -qx 'cflags -O1' "$tree/build/inform6/inform6.manifest"; then ok "CFLAGS=-O1: in the manifest"
else not_ok "CFLAGS=-O1: not in the manifest"; fi
build && expect_built_compiler "CFLAGS back" "built from or with something else"
echo '/* changed */' >> "$tree/build/inform6/src/header.h"
build && expect_built_compiler "the compiler's source changed" "older than its source" &&
    expect_first "the compiler's source changed"
if grep -q 'differs from' "$work/log" && ! grep -q 'changed' "$tree/build/inform6/src/header.h"; then
    ok "the compiler's source changed: restored"
else not_ok "the compiler's source changed: not restored"; fi

# ---- patches
mv "$tree/m2/patches/zork3.patch" "$work/zork3.patch"
mark
build && expect_rebuilt "zork3's patch removed" "zork3 " && expect_built_compiler "zork3's patch removed" ""
if grep -q surprisingly "$tree/build/m2/src/zork3/3actions.zil"; then ok "zork3's patch removed: the source unpatched"
else not_ok "zork3's patch removed: the source still patched"; fi
mv "$work/zork3.patch" "$tree/m2/patches/zork3.patch"
mark
build && expect_rebuilt "zork3's patch back" "zork3 " && expect_first "zork3's patch back"

mkdir -p "$work/a" "$work/b"
cp "$tree/reference/zil/zork2/gverbs.zil" "$work/a/gverbs.zil"
sed 's/Time passes\.\.\./Time flies.../' "$work/a/gverbs.zil" > "$work/b/gverbs.zil"
(cd "$work" && diff -u a/gverbs.zil b/gverbs.zil) > "$tree/m2/patches/zork2.patch"
mark
build && expect_rebuilt "a zork2 patch added" "zork2 "
if grep -q 'Time flies' "$tree/build/m2/src/zork2/gverbs.zil"; then ok "a zork2 patch added: the source patched"
else not_ok "a zork2 patch added: the source not patched"; fi
sed 's/Time flies/Time crawls/' "$tree/m2/patches/zork2.patch" > "$work/p" && mv "$work/p" "$tree/m2/patches/zork2.patch"
touch -r "$work/mark" "$tree/m2/patches/zork2.patch"    # older than what it made: only its contents tell
mark
build && expect_rebuilt "the zork2 patch changed" "zork2 "
if grep -q 'Time crawls' "$tree/build/m2/src/zork2/gverbs.zil"; then ok "the zork2 patch changed: the source patched again"
else not_ok "the zork2 patch changed: the old patch's source"; fi
rm "$tree/m2/patches/zork2.patch"
mark
build && expect_rebuilt "the zork2 patch removed" "zork2 " && expect_first "the zork2 patch removed"

# ---- release and serial number
first_header=$(header zork1)
mark
build M2_RELEASE=7 && expect_rebuilt "M2_RELEASE=7" "zork1 zork2 zork3 "
for g in zork1 zork2 zork3; do
    h=$(header $g)
    if [ "${h%% *}" = 7 ] && [ "${h#* }" = "${first_header#* }" ]; then ok "M2_RELEASE=7: $g is release 7"
    else not_ok "M2_RELEASE=7: $g is release/serial $h"; fi
done
mark
build && expect_rebuilt "M2_RELEASE back" "zork1 zork2 zork3 " && expect_first "M2_RELEASE back"
want=$(date -u -d "@$((sde + 86400 * 400))" +%y%m%d)
saved_sde=$sde
sde=$((sde + 86400 * 400))
mark
build && expect_rebuilt "SOURCE_DATE_EPOCH changed" "zork1 zork2 zork3 "
for g in zork1 zork2 zork3; do
    h=$(header $g)
    if [ "$h" = "${first_header%% *} $want" ]; then ok "SOURCE_DATE_EPOCH changed: $g has serial number $want"
    else not_ok "SOURCE_DATE_EPOCH changed: $g is release/serial $h, not ${first_header%% *} $want"; fi
done
sde=$saved_sde
mark
build && expect_rebuilt "SOURCE_DATE_EPOCH back" "zork1 zork2 zork3 " && expect_first "SOURCE_DATE_EPOCH back"
mark
build && expect_rebuilt "nothing changed at the end" ""

echo "M2 build: $pass passed, $fail failed"
if [ "$fail" -ne 0 ] || [ "${KEEP:-0}" = 1 ]; then
    echo "work directory: $work"
else
    rm -rf "$work"
fi
[ "$fail" -eq 0 ]
