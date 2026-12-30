#!/bin/sh
# Builds blood/actlog (release) as the static library this crate links.
# Blood must be installed already (../../BLOOD_VERSION).
#
#   target/m-actlog/blood/libva_actlog.a
#
# VA_PKG=<dir> builds another copy of the package (the deliberately broken
# ones of the report) into VA_OUT=<dir>. VA_BENCH=1: with the bench's loops,
# into blood-bench; then VA_BLOOD_LIB_DIR=<that> cargo run --release --features bench --bin bench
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
if [ -z "${VA_PKG:-}" ]; then harness/actlog/sync-copies.sh --check; fi
# No secret text copied by `.clone()` (blood/merge/entry.blood, "copying").
[ -n "${VA_PKG:-}" ] || python3 -I scripts/check-clones.py merge actlog
pkg=${VA_PKG:-$(pwd)/blood/actlog}
if [ -n "${VA_BENCH:-}" ]; then
    # The package with the bench's loops beside it.
    out=${VA_OUT:-$(pwd)/target/m-actlog/blood-bench}
    rm -rf "$out/src"; mkdir -p "$out/src/actlog"
    cp "$pkg"/*.blood harness/actlog/bench/bench.blood "$out/src/actlog/"
    rm -f "$out/src/actlog"/*_tests.blood
    VA_OUT=$out
    pkg=$out/src/actlog
fi
out=${VA_OUT:-$(pwd)/target/m-actlog/blood}
mkdir -p "$out"
cd "$pkg"
blood build actlog --release --emit staticlib --emit-header "$out/va.h" -o "$out/libva_actlog.a"
ls -l "$out"
