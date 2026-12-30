#!/bin/sh
# Builds blood/emergency (release) as the static library this crate links.
# Blood must be installed already (../../BLOOD_VERSION).
#
#   target/m-emergency/blood/libvem_emergency.a
#
# VE_PKG=<dir> builds another copy of the package (the deliberately broken
# ones of the report) into VE_OUT=<dir>. VE_BENCH=1: with the bench's loops,
# into blood-bench; then VE_BLOOD_LIB_DIR=<that> cargo run --release --features bench --bin bench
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
if [ -z "${VE_PKG:-}" ]; then harness/emergency/sync-copies.sh --check; fi
pkg=${VE_PKG:-$(pwd)/blood/emergency}
if [ -n "${VE_BENCH:-}" ]; then
    # The package with the bench's loops beside it.
    out=${VE_OUT:-$(pwd)/target/m-emergency/blood-bench}
    rm -rf "$out/src"; mkdir -p "$out/src/emergency"
    cp "$pkg"/*.blood harness/emergency/bench/bench.blood "$out/src/emergency/"
    rm -f "$out/src/emergency"/*_tests.blood
    VE_OUT=$out
    pkg=$out/src/emergency
fi
out=${VE_OUT:-$(pwd)/target/m-emergency/blood}
mkdir -p "$out"
cd "$pkg"
blood build emergency --release --emit staticlib --emit-header "$out/vem.h" -o "$out/libvem_emergency.a"
ls -l "$out"
