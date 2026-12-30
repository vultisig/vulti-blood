#!/bin/sh
# Builds blood/sync (release) as the static library this crate links.
# Blood must be installed already (../../BLOOD_VERSION).
#
#   target/m-sync/blood/libvy_sync.a
#
# VY_PKG=<dir> builds another copy of the package (the deliberately broken
# ones of the report) into VY_OUT=<dir>.
#
# With the word `bench`: the package and bench/seam_bench.blood, into
# target/m-sync/blood-bench, for the benchmark only.
set -eu
cd "$(dirname "$0")/../.."
PATH="$PATH:$HOME/.blood/bin"
export PATH BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1
echo "blood: $(command -v blood), $(blood --version)" >&2   # the caller's, else the installed one; the hash tells the fork from upstream's
# The build hash differs per platform; version and store vintage must match.
want=$(sed 's/(#[0-9a-f]*, /(/' BLOOD_VERSION)
have=$(blood --version | sed 's/(#[0-9a-f]*, /(/')
[ "$want" = "$have" ] || case "$have" in
    "blood ${VB_BLOOD:-none} "*) ;;
    *) echo "this is '$have', pinned is '$want': VB_BLOOD=<version> to build with it" >&2; exit 1 ;;
esac
if [ -z "${VY_PKG:-}" ]; then harness/sync/sync-copies.sh --check; fi
# No secret text copied by `.clone()` (blood/merge/entry.blood, "copying").
[ -n "${VY_PKG:-}" ] || python3 -I scripts/check-clones.py merge sync
if [ "${1:-}" = bench ]; then
    VY_PKG=$(pwd)/target/m-sync/bench-pkg VY_OUT=$(pwd)/target/m-sync/blood-bench
    rm -rf "$VY_PKG"; mkdir -p "$VY_PKG"
    cp blood/sync/*.blood harness/sync/bench/seam_bench.blood "$VY_PKG/"
fi
out=${VY_OUT:-$(pwd)/target/m-sync/blood}
mkdir -p "$out"
cd "${VY_PKG:-blood/sync}"
blood build sync --release --emit staticlib --emit-header "$out/vy.h" -o "$out/libvy_sync.a"
ls -l "$out"
