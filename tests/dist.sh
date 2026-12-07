#!/bin/sh
#
# scripts/check-dist against broken packages: each case changes a copy
# of the staged games root, makes a ZIP of it with scripts/mkzip, and
# check-dist must refuse it. The launcher-rule cases change the template
# too, so that only the rules (not the comparison with the template)
# can catch them.
#
# usage: tests/dist.sh      (after make: needs build/stage/root)
# Environment: KEEP=1 keeps the work directory.

set -u

top=$(cd "$(dirname "$0")/.." && pwd)
cd "$top" || exit 2
version=$(cat VERSION)
root=build/stage/root
[ -f "$root/ZORK1.BAT" ] || { echo "$root missing: run make" >&2; exit 2; }

work=$(mktemp -d "${TMPDIR:-/tmp}/zork123-dist-t.XXXXXX")
pass=0
fail=0
ok()     { pass=$((pass + 1)); echo "ok: $*"; }
not_ok() { fail=$((fail + 1)); echo "not ok: $*"; }

# zipit DIR TEMPLATE: ZIP DIR, check it with TEMPLATE; status of check-dist
zipit() {
    rm -f "$work/zork123-$version.zip"
    scripts/mkzip "$work/zork123-$version.zip" "$1" &&
    (cd "$work" && sha256sum "zork123-$version.zip" > "zork123-$version.zip.sha256") &&
    ZORK123_LAUNCH_TEMPLATE=$2 scripts/check-dist "$work/zork123-$version.zip" "$version" \
        > "$work/check.out" 2>&1
}

# refuse NAME 'SHELL COMMANDS': run them in a fresh copy (cwd), then check
refuse() {
    rm -rf "$work/t" && cp -R "$root" "$work/t"
    cp dist/LAUNCH.BAT "$work/LAUNCH.BAT"
    (cd "$work/t" && T=$work/LAUNCH.BAT && eval "$2")
    if zipit "$work/t" "$work/LAUNCH.BAT"; then
        not_ok "$1: accepted"
    elif grep -q '^not ok' "$work/check.out"; then
        ok "$1: refused ($(grep '^not ok' "$work/check.out" | grep -v 'is not .*LAUNCH.BAT' | head -1 | cut -c9-))"
    else
        not_ok "$1: failed without saying why"; cat "$work/check.out"
    fi
}

rm -rf "$work/t" && cp -R "$root" "$work/t"
if zipit "$work/t" dist/LAUNCH.BAT; then ok "the staged games root passes"
else not_ok "the staged games root fails"; cat "$work/check.out"; fi

# the layout
refuse "a launcher missing" 'rm ZORK3.BAT'
refuse "an extra file" 'echo x > ZORK123/EXTRA.TXT'
refuse "a name that is not 8.3" 'mv ZORK123/README.TXT ZORK123/README.TEXT'
refuse "a lower-case name" 'mv ZORK1.BAT zork1.bat'
refuse "the resource directory not 8.3" 'mv ZORK123 ZORK123-0'
# the contents
refuse "a story changed" 'printf x | dd of=ZORK123/ZORK2.Z3 bs=1 seek=100 conv=notrunc 2>/dev/null'
refuse "a launcher with LF line ends" 'tr -d "\r" < ZORK1.BAT > x && mv x ZORK1.BAT'
refuse "a launcher without its last CR LF" 'head -c -2 ZORK2.BAT > x && mv x ZORK2.BAT'
refuse "a launcher not from the template" 'sed -i "s/^CD \.\.\r$/REM\r/" ZORK1.BAT'
refuse "launchers swapped" 'mv ZORK1.BAT x && mv ZORK2.BAT ZORK1.BAT && mv x ZORK2.BAT'

# the launcher rules, with the template changed to match
bad() {   # NAME SED-EXPRESSION applied to the template and the launchers
    refuse "$1" "sed -i '$2' \$T && for n in 1 2 3; do \"$top/scripts/launcher\" \$n $version < \$T > ZORK\$n.BAT; done"
}
# each adds one line after @ECHO OFF, keeping the lines check-dist
# requires, so that only the rules can catch it
bad "rules: an absolute path"        's/^@ECHO OFF$/@ECHO OFF\nIF NOT EXIST C:\\DOS\\Z16.EXE GOTO END/'
bad "rules: a path from the root"    's/^@ECHO OFF$/@ECHO OFF\nIF NOT EXIST \\DOS\\Z16.EXE GOTO END/'
bad "rules: a PATH change"           's/^@ECHO OFF$/@ECHO OFF\nPATH ZORK123/'
bad "rules: a SET"                   's/^@ECHO OFF$/@ECHO OFF\nSET GRSAVE=SAVES/'
bad "rules: a variable"              's/^@ECHO OFF$/@ECHO OFF\nECHO %1/'
bad "rules: CALL"                    's/^@ECHO OFF$/@ECHO OFF\nCALL ZORK123\\SETUP/'
bad "rules: a command extension"     's/^IF NOT EXIST/IF \/I NOT EXIST/'
bad "rules: a parent directory"      's/^@ECHO OFF$/@ECHO OFF\nIF NOT EXIST ..\\DOS GOTO END/'
bad "rules: GRSAVE"                  's/^@ECHO OFF$/@ECHO OFF\nREM\nECHO GRSAVE/'
bad "rules: no CD .."                '/^CD \.\.$/d'
bad "rules: a GOTO without its label" 's/^:END$/:FINISH/'
# the allowlist (review of #6): forms the old token checks let through
bad "rules: IF EXIST ... SET"        's/^@ECHO OFF$/@ECHO OFF\nIF EXIST SOMETHING SET FOO=OTHER/'
bad "rules: IF EXIST ... GOTO unknown" 's/^@ECHO OFF$/@ECHO OFF\nIF EXIST SOMETHING GOTO UNKNOWN/'
bad "rules: IF EXIST 8.3 GOTO unknown" 's/^@ECHO OFF$/@ECHO OFF\nIF EXIST ZORK123\\README.TXT GOTO UNKNOWN/'
bad "rules: GOTO unknown"            's/^@ECHO OFF$/@ECHO OFF\nGOTO UNKNOWN/'
bad "rules: IF ERRORLEVEL"           's/^@ECHO OFF$/@ECHO OFF\nIF ERRORLEVEL 1 GOTO END/'
bad "rules: IF ==, another condition" 's/^@ECHO OFF$/@ECHO OFF\nIF A==A GOTO END/'
bad "rules: IF EXIST ... CD"         's/^@ECHO OFF$/@ECHO OFF\nIF EXIST SOMETHING CD ZORK123/'
bad "rules: FOR"                     's/^@ECHO OFF$/@ECHO OFF\nFOR X IN (A) DO ECHO X/'
bad "rules: another program"         's/^@ECHO OFF$/@ECHO OFF\nDEL ZORK123\\README.TXT/'
bad "rules: another game"            's/^Z16 \(.*\)$/Z16 \1\nZ16 ZORK9.Z3/'
bad "rules: Z16 twice"               's/^Z16 \(.*\)$/Z16 \1\nZ16 \1/'
bad "rules: Z16 with an option"      's/^Z16 /Z16 -M /'
bad "rules: CD .. before Z16"        '/^CD \.\.$/d; s/^CD ZORK123$/CD ZORK123\nCD ../'
bad "rules: ECHO redirected"         's/^ECHO \(.*\) not found\.$/ECHO \1 not found. >ERR.TXT/'
bad "rules: REM piped"               's/^REM /REM | /'
bad "rules: ECHO ON"                 's/^@ECHO OFF$/@ECHO OFF\nECHO ON/'
bad "rules: a label twice"           's/^:END$/:END\n:END/'
bad "rules: lower case"              's/^CD ZORK123$/cd ZORK123/'
bad "rules: @ECHO OFF not first"     's/^@ECHO OFF$/REM\n@ECHO OFF/'
bad "rules: a path with ."           's/^IF NOT EXIST ZORK123/IF NOT EXIST .\\ZORK123/'

# the licenses (review of #6): Microsoft's for the stories, and this
# repository's for the launchers and the packaging, both present
refuse "licenses: ZORK123.LIC missing" 'rm ZORK123/ZORK123.LIC'
refuse "licenses: ZORK123.LIC changed" 'sed -i "s/Graham Ollis/Someone Else/" ZORK123/ZORK123.LIC'
refuse "licenses: ZORK123.LIC with LF ends" 'tr -d "\r" < ZORK123/ZORK123.LIC > x && mv x ZORK123/ZORK123.LIC'
refuse "licenses: LICENSE.TXT replaced by ZORK123.LIC" 'cp ZORK123/ZORK123.LIC ZORK123/LICENSE.TXT'
refuse "licenses: ZORK123.LIC replaced by LICENSE.TXT" 'cp ZORK123/LICENSE.TXT ZORK123/ZORK123.LIC'

echo "dist tests: $pass passed, $fail failed"
if [ "$fail" -ne 0 ] || [ "${KEEP:-0}" = 1 ]; then
    echo "work directory: $work"
else
    rm -rf "$work"
fi
[ "$fail" -eq 0 ]
