#!/bin/sh
# Builds blood/emergency (release) as the static library this crate links.
# The compiler is release/pins' (scripts/compiler.sh).
#
#   target/m-emergency/blood/libvem_emergency.a
#
# VE_PKG=<dir> builds another copy of the package (the deliberately broken
# ones of the report) into VE_OUT=<dir>. VE_BENCH=1: with the bench's loops,
# into blood-bench; then VE_BLOOD_LIB_DIR=<that> cargo run --release --features bench --bin bench
set -eu
cd "$(dirname "$0")/.."
PATH="$PATH:$HOME/.blood/bin"
export PATH BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1
scripts/compiler.sh harness-emergency   # release/pins' compiler and no other (VB_BLOOD=<version>: a trial)
if [ -z "${VE_PKG:-}" ]; then harness-emergency/sync-copies.sh --check; fi
pkg=${VE_PKG:-$(pwd)/blood/emergency}
if [ -n "${VE_BENCH:-}" ]; then
    # The package with the bench's loops beside it.
    out=${VE_OUT:-$(pwd)/target/m-emergency/blood-bench}
    rm -rf "$out/src"; mkdir -p "$out/src/emergency"
    cp "$pkg"/*.blood harness-emergency/bench/bench.blood "$out/src/emergency/"
    rm -f "$out/src/emergency"/*_tests.blood
    VE_OUT=$out
    pkg=$out/src/emergency
fi
out=${VE_OUT:-$(pwd)/target/m-emergency/blood}
mkdir -p "$out"
cd "$pkg"
blood build emergency --release --emit staticlib --emit-header "$out/vem.h" -o "$out/libvem_emergency.a"
ls -l "$out"
