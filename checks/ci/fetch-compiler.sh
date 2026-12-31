#!/bin/bash
# fetch-compiler.sh      the pinned compiler and the pinned toolkit's std store, in seconds, into $VT (default /opt/vt-gate): the artifact that
# .github/workflows/compiler.yml built on a machine of GitHub's. Then: . $VT/env.sh
# Wants `gh` with a login that reads this repository. Exit 3: nothing to fetch (no artifact of these pins, or no gh): checks/ci/tools.sh builds it.
# What comes is refused unless the compiler's SHA-256 is BLOOD_COMPILER_SHA256 of release/pins: the artifact is a way to the pinned bytes, never
# another pin. The std store has no pin of its own: it is taken from a run on this repository's own
# main alone, never from a branch's or a fork's, which could give another one under the same name.
set -eu; here=$(cd "$(dirname "$0")" && pwd); root=$(cd "$here/../.." && pwd); V=${VT:-/opt/vt-gate}; mkdir -p "$V"; cd "$V"
pin() { v=$(sed -n "s/^$1=//p" "$root/release/pins" | head -1); [ -n "$v" ] || { echo "fetch-compiler: release/pins has no $1" >&2; exit 1; }; printf %s "$v"; }
COMMIT=$(pin BLOOD_COMPILER); BIN=$(pin BLOOD_COMPILER_SHA256); UI=$(pin BLOOD_UI); REPO=$(pin BLOOD_REPO); name=blood-$(echo "$BIN" | cut -c1-16)-$(echo "$UI" | cut -c1-12)-std2
is() { [ -f "$1" ] && [ "$(sha256sum < "$1" | cut -c1-64)" = "$2" ]; }
if ! is compiler/blood "$BIN" || [ "$(cat std-of 2> /dev/null)" != "$BIN $COMMIT" ]; then
    command -v gh > /dev/null || { echo "fetch-compiler: no gh here" >&2; exit 3; }
    id=$(gh api "repos/vultisig/vulti-blood/actions/artifacts?name=$name&per_page=20" --jq '[.artifacts[] | select((.expired | not) and .workflow_run.head_branch == "main" and .workflow_run.head_repository_id == .workflow_run.repository_id)] | sort_by(.created_at) | last | .id // empty' 2> /dev/null) || id=
    [ -n "$id" ] || { echo "fetch-compiler: no artifact $name (the compiler workflow has not run for these pins, or it has gone after 90 days)" >&2; exit 3; }
    rm -rf fetched; mkdir fetched
    gh api "repos/vultisig/vulti-blood/actions/artifacts/$id/zip" > fetched/a.zip && (cd fetched && unzip -q a.zip && tar -xf blood.tar) || { echo "fetch-compiler: artifact $id did not come whole" >&2; rm -rf fetched; exit 3; }
    is fetched/compiler/blood "$BIN" || { echo "fetch-compiler: artifact $id holds $(sha256sum < fetched/compiler/blood | cut -c1-64), release/pins names $BIN: refused" >&2; rm -rf fetched; exit 1; }
    [ "$(cat fetched/std-of)" = "$BIN $COMMIT" ] || { echo "fetch-compiler: artifact $id's std store is not of these pins: refused" >&2; rm -rf fetched; exit 1; }
    rm -rf compiler std std-of; mv fetched/compiler fetched/std fetched/std-of .; rm -rf fetched; chmod +x compiler/blood
fi
[ -d src/.git ] || { git init -q src; git -C src remote add origin "$REPO"; }
git -C src cat-file -e "$UI^{commit}" 2> /dev/null || git -C src fetch -q --depth 1 origin "$UI"
# The std store by its bytes too, where release/pins has BLOOD_STD_SHA256: the digest of its files' digests, in the order of their names
# (it is the same on every build: two here gave one). Without that line the store stands on the compiler's sum and the toolkit's commit alone.
STD=$(sed -n 's/^BLOOD_STD_SHA256=//p' "$root/release/pins" | head -1)
if [ -n "$STD" ]; then
    got=$(cd std && find . -type f | LC_ALL=C sort | xargs sha256sum | sha256sum | cut -c1-64)
    [ "$got" = "$STD" ] || { echo "fetch-compiler: the std store in $V/std is $got, release/pins names $STD" >&2; exit 1; }
fi
# Which std the store is of, by the one folder under k2-std: BLOOD_STD_KEY of release/pins is the pinned compiler's own std (the toolkit
# branch's older std gives another name), on any host; refused on another.
KEY=$(sed -n 's/^BLOOD_STD_KEY=//p' "$root/release/pins" | head -1); key=$(ls std/k2-std 2> /dev/null | tr '\n' ' ' | sed 's/ $//')
[ -z "$KEY" ] || [ "$key" = "$KEY" ] || { echo "fetch-compiler: the std store in $V/std is of the std '$key', release/pins names $KEY (BLOOD_STD_KEY)" >&2; exit 1; }
mkdir -p bin; ln -sfn "$V/compiler/blood" bin/blood
echo "export BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1 BLOOD_SRC=$V/src BLOOD_STD_STORE=$V/std BLOOD_CACHE_DIR=\${BLOOD_CACHE_DIR:-$V/cache} PATH=$V/bin:\$PATH" > env.sh
echo "fetch-compiler: $(bin/blood --version), SHA-256 $BIN, toolkit $UI, in $V"
