#!/bin/sh
# The small operations timed inside each language: a copy of blood/shares with
# bench/loops_*.blood added, linked by examples/loops.rs alone.
#   harness/shares/loops.sh <work folder>
set -eu
cd "$(dirname "$0")"
work=$(mkdir -p "$1" && cd "$1" && pwd); rm -rf "$work/pkg"; mkdir -p "$work/pkg"
cp ../../blood/shares/*.blood bench/loops_p384.blood "$work/pkg/"
sed -e '/^ *\/\//!s/384/256/g' -e 's/\b49\b/33/g' -e 's/\b48\b/32/g' bench/loops_p384.blood > "$work/pkg/loops_p256.blood"
sed -e '/^ *\/\//!s/loops384/loops_ed/g; /^ *\/\//!s/vsh_loop384/vsh_looped/g; /^ *\/\//!s/shares\.c384/shares.ced/g' -e 's/\b49\b/32/g' -e 's/\b48\b/32/g' bench/loops_p384.blood > "$work/pkg/loops_ed.blood"
VSH_PKG="$work/pkg" VSH_OUT="$work/lib" ./build-blood.sh > "$work/build.log" 2>&1 || { tail -20 "$work/build.log"; exit 1; }
VSH_BLOOD_LIB_DIR="$work/lib" CARGO_TARGET_DIR="$work/target" cargo run --offline --locked --release --features loops --example loops
