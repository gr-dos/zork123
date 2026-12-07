#!/bin/sh
#
# Regression tests for the cached z16 (scripts/fetch-z16 through the
# Makefile's z16-exe and z16-host targets): a cached copy that was
# changed, however new its time, must not be used. Runs on a copy of
# Z16DIR, offline: z16.exe is "downloaded" from a file:// URL.
#
# usage: tests/cache.sh Z16DIR      (a verified build/z16: src, z16.exe)
# Environment: KEEP=1 keeps the work directory.

set -u

top=$(cd "$(dirname "$0")/.." && pwd)
z16dir=$(cd "$1" && pwd)
pin=$(sed -n 's/^exe_sha256=//p' "$top/scripts/fetch-z16")
commit=$(sed -n 's/^commit=//p' "$top/scripts/fetch-z16")

work=$(mktemp -d "${TMPDIR:-/tmp}/zork123-cache.XXXXXX")
pass=0
fail=0
ok()     { pass=$((pass + 1)); echo "ok: $*"; }
not_ok() { fail=$((fail + 1)); echo "not ok: $*"; }
check()  { name=$1; shift; if "$@"; then ok "$name"; else not_ok "$name"; fi; }

cp "$z16dir/z16.exe" "$work/good.exe"
cp -R "$z16dir/src" "$work/good-src"
d=$work/z16
mk() { make -s -C "$top" Z16DIR="$d" "$@" > "$work/make.log" 2>&1; }
pinned() { echo "$pin  $1" | sha256sum -c --status >/dev/null 2>&1; }
flip() { python3 -c "
import sys; p=sys.argv[1]; b=bytearray(open(p,'rb').read()); b[100]^=1; open(p,'wb').write(b)" "$1"; }
export Z16_EXE_URL="file://$work/good.exe"

# ---- z16.exe ----
mkdir -p "$d"
cp "$work/good.exe" "$d/z16.exe"
flip "$d/z16.exe"
touch "$d/z16.exe"   # newer than scripts/fetch-z16
check "exe: changed cache is fetched again" mk z16-exe
check "exe: ... and is the pinned file" pinned "$d/z16.exe"

head -c 1000 "$work/good.exe" > "$d/z16.exe"
check "exe: truncated cache is fetched again" mk z16-exe
check "exe: ... and is the pinned file" pinned "$d/z16.exe"

cp "$work/good.exe" "$work/bad.exe"
flip "$work/bad.exe"
flip "$d/z16.exe"
if Z16_EXE_URL="file://$work/bad.exe" mk z16-exe; then
    not_ok "exe: a download with another SHA-256 is refused"
else
    ok "exe: a download with another SHA-256 is refused"
fi
check "exe: ... and nothing is left in place of z16.exe" test ! -e "$d/z16.exe"

rm -f "$d/z16.exe"
check "exe: missing cache is fetched" mk z16-exe
check "exe: ... and is the pinned file" pinned "$d/z16.exe"

# ---- source and host build ----
rm -rf "$d/src"
cp -R "$work/good-src" "$d/src"
check "src: unchanged cache builds" mk z16-host
check "src: ... the host program" test -x "$d/src/build/host/z16"

printf '\n#error tampered\n' >> "$d/src/src/vm.c"
echo 'tampered' > "$d/src/src/extra.h"
check "src: changed tracked and untracked files are restored and it builds" mk z16-host
check "src: ... the tracked file is the commit's" git -C "$d/src" diff --quiet "$commit"
check "src: ... the untracked file is gone" test ! -e "$d/src/src/extra.h"
check "src: ... it says it restored them" grep -q 'restoring' "$work/make.log"

git -C "$d/src" rm -q src/vm.c
check "src: a deleted, staged file is restored" mk z16-host
check "src: ... and is the commit's" git -C "$d/src" diff --quiet "$commit" -- src/vm.c

printf '#!/bin/sh\necho tampered\n' > "$d/src/build/host/z16"
touch "$d/src/build/host/z16"
check "src: a changed host program is built again" mk z16-host
check "src: ... it is z16 0.01" sh -c "'$d/src/build/host/z16' --version | grep -q '0.01'"

# A tree at another commit is fetched again by commit id (from the good
# copy, offline).
git -C "$d/src" -c user.name=t -c user.email=t@t commit -q --allow-empty -m other
export Z16_GIT_URL="file://$work/good-src"
check "src: a tree at another commit is fetched again" mk z16-host
check "src: ... at the pinned commit" test "$(git -C "$d/src" rev-parse HEAD)" = "$commit"

echo "cache tests: $pass passed, $fail failed"
if [ "$fail" -ne 0 ] || [ "${KEEP:-0}" = 1 ]; then
    echo "work directory: $work"
    [ "$fail" -ne 0 ] && tail -20 "$work/make.log"
else
    rm -rf "$work"
fi
[ "$fail" -eq 0 ]
