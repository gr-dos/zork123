#!/bin/sh
#
# scripts/release against a fake GitHub (tests/gh-stub): a first
# release, a failure part way and its retry, a tag without a release, a
# release that lacks an asset, a complete release left alone, an asset
# that differs from the build, a release list that lags a new release,
# and GitHub errors.
#
# usage: tests/release.sh     (after make: needs build/dist and
#                              build/stage, and HEAD as the commit)
# Environment: KEEP=1 keeps the work directory.

set -u

top=$(cd "$(dirname "$0")/.." && pwd)
cd "$top" || exit 2
version=$(cat VERSION)
zip=zork123-$version.zip
sum=$zip.sha256
head=$(git rev-parse HEAD)
[ -f "build/dist/$sum" ] || { echo "build/dist/$sum missing: run make" >&2; exit 2; }

work=$(mktemp -d "${TMPDIR:-/tmp}/zork123-rel.XXXXXX")
pass=0
fail=0
ok()     { pass=$((pass + 1)); echo "ok: $*"; }
not_ok() { fail=$((fail + 1)); echo "not ok: $*"; }
check()  { name=$1; shift; if "$@"; then ok "$name"; else not_ok "$name"; fi; }
refuses() { name=$1; shift; if "$@" > "$work/out" 2>&1; then not_ok "$name"; cat "$work/out"; else ok "$name"; fi; }

export GH="$top/tests/gh-stub" GITHUB_REPOSITORY=gr-dos/zork123 GITHUB_SHA="$head"
n=0
fresh() {   # a new fake GitHub for one scenario
    n=$((n + 1))
    GH_STUB=$work/gh$n
    export GH_STUB
    mkdir -p "$GH_STUB/assets"
}
rel()      { scripts/release "$@" > "$work/out" 2>&1; }
state_is() { scripts/release state "$version" > "$work/state" 2>&1 &&
             grep -qx "state=$1" "$work/state" && grep -qx "commit=$2" "$work/state"; }
complete() { [ "$(cat "$GH_STUB/tag")" = "$head" ] &&
             cmp -s "$GH_STUB/assets/$zip" "build/dist/$zip" &&
             cmp -s "$GH_STUB/assets/$sum" "build/dist/$sum" &&
             grep -q '"draft": false' "$GH_STUB/release.json"; }
no_tag()   { [ ! -e "$GH_STUB/tag" ]; }

# 1. first release
fresh
check "new: no tag, no release" state_is new "$head"
check "new: publish" rel publish "$version" new "$head"
check "new: published, tag at the commit, both assets" complete
check "new: then complete" state_is complete "$head"

# 2. the .sha256 upload fails: a draft is left, no tag; a retry finishes it
fresh
echo "upload:$sum" > "$GH_STUB/fail"
refuses "partial: publish fails when an upload fails" scripts/release publish "$version" new "$head"
check "partial: no tag was made" no_tag
rm "$GH_STUB/fail"
check "partial: incomplete, from the draft's target commit" state_is incomplete "$head"
check "partial: retry" rel publish "$version" incomplete "$head"
check "partial: retry kept the uploaded ZIP" grep -q "already has $zip" "$work/out"
check "partial: published, tag at the commit, both assets" complete

# 3. a tag without a release: released from the tag, which does not move
fresh
echo "$head" > "$GH_STUB/tag"
check "tag: state tag at the tag's commit" state_is tag "$head"
check "tag: publish" rel publish "$version" tag "$head"
check "tag: published on the existing tag" complete
check "tag: created with --verify-tag" grep -q 'release create .*--verify-tag' "$GH_STUB/log"

fresh
echo 1111111111111111111111111111111111111111 > "$GH_STUB/tag"
check "tag: a tag on another commit is released from that commit" \
    state_is tag 1111111111111111111111111111111111111111
refuses "tag: publish refuses when HEAD is not that commit" \
    scripts/release publish "$version" tag 1111111111111111111111111111111111111111

# 4. a published release without its .sha256: the asset is added
fresh
echo "$head" > "$GH_STUB/tag"
echo '{"tag_name": "v'"$version"'", "draft": false, "target_commitish": "main"}' > "$GH_STUB/release.json"
cp "build/dist/$zip" "$GH_STUB/assets/"
check "missing asset: incomplete" state_is incomplete "$head"
check "missing asset: publish" rel publish "$version" incomplete "$head"
check "missing asset: complete" complete

# 5. a complete release is left alone, and verified
cp "$GH_STUB/log" "$work/log.before"
check "complete: publish does nothing but verify" rel publish "$version" complete "$head"
check "complete: no create, upload or edit" \
    sh -c "! diff '$work/log.before' '$GH_STUB/log' | grep -q 'release \\(create\\|upload\\|edit\\)'"
check "complete: verify" rel verify "$version"
echo "0000  $zip" > "$GH_STUB/assets/$sum"
refuses "complete: verify fails when the .sha256 does not match the ZIP" \
    scripts/release verify "$version"

# 6. a draft whose ZIP is not this build's: not replaced
fresh
echo '{"tag_name": "v'"$version"'", "draft": true, "target_commitish": "'"$head"'"}' > "$GH_STUB/release.json"
echo 'other' > "$GH_STUB/assets/$zip"
refuses "differs: publish refuses" scripts/release publish "$version" incomplete "$head"
check "differs: the asset was not replaced" grep -qx other "$GH_STUB/assets/$zip"
check "differs: not published, no tag" no_tag

# 7. a published release with no tag, and GitHub errors, fail
fresh
echo '{"tag_name": "v'"$version"'", "draft": false, "target_commitish": "main"}' > "$GH_STUB/release.json"
refuses "no tag: a published release without its tag fails" scripts/release state "$version"
fresh
echo api > "$GH_STUB/fail"
refuses "errors: an HTTP 500 is a failure, not a missing tag" scripts/release state "$version"
check "errors: ... and nothing was created" sh -c "! grep -q 'release create' '$GH_STUB/log'"

# 8. the release list lags a release just created (v0.01's first run)
export ZORK123_RELEASE_WAIT=0
fresh
echo 3 > "$GH_STUB/lag"
check "lag: publish waits for the new release to be listed" rel publish "$version" new "$head"
check "lag: ... it said so" grep -q 'not listed yet' "$work/out"
check "lag: published, tag at the commit, both assets" complete
fresh
echo 99 > "$GH_STUB/lag"
refuses "lag: publish gives up on a release that never appears" \
    env ZORK123_RELEASE_TRIES=3 scripts/release publish "$version" new "$head"
check "lag: ... and no tag was made" no_tag

# 9. publish refuses a state that changed since it was computed
fresh
refuses "stale: publish refuses a state that is no longer true" \
    scripts/release publish "$version" tag "$head"

echo "release tests: $pass passed, $fail failed"
if [ "$fail" -ne 0 ] || [ "${KEEP:-0}" = 1 ]; then
    echo "work directory: $work"
else
    rm -rf "$work"
fi
[ "$fail" -eq 0 ]
