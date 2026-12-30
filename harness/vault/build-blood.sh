#!/bin/sh
# Builds blood/vault (release) as the static library this crate links.
# Blood must be installed already (../../BLOOD_VERSION).
#
#   target/m-vault/blood/libvv_vault.a
#
# VV_PKG=<dir> builds another copy of the package (the deliberately broken
# ones of the report) into VV_OUT=<dir>.
#
# With the word `bench`: the package and bench/seam_bench.blood, into
# target/m-vault/blood-bench, for the benchmark only.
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
if [ -z "${VV_PKG:-}" ]; then harness/vault/sync-copies.sh --check; fi
# No secret text copied by `.clone()` (blood/merge/entry.blood, "copying").
[ -n "${VV_PKG:-}" ] || python3 -I scripts/check-clones.py merge vault
if [ "${1:-}" = bench ]; then
    VV_PKG=$(pwd)/target/m-vault/bench-pkg VV_OUT=${VV_OUT:-$(pwd)/target/m-vault/blood-bench}
    mkdir -p "$VV_PKG"
    # Copies of files that are gone from the package would be built too.
    find "$VV_PKG" -maxdepth 1 -name "*.blood" -type f -delete
    cp blood/vault/*.blood harness/vault/bench/seam_bench.blood "$VV_PKG/"
fi
out=${VV_OUT:-$(pwd)/target/m-vault/blood}
mkdir -p "$out"
cd "${VV_PKG:-blood/vault}"
blood build vault --release --emit staticlib --emit-header "$out/vv.h" -o "$out/libvv_vault.a"
ls -l "$out"
