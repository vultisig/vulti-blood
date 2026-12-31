#!/bin/sh
# The library's parts against the Rust's answers on arm64 Linux, under qemu-aarch64 (move to 0.0.27, core).
#   arm64-diff.sh <folder with own/test and clang/test, arm64> <work folder> [part ...]
# The cases, with the Rust's answers in them, come from the x86-64 case program (mac/differential);
# QEMU: the emulator and its -L root. One seed after the other, both back ends; prints each run's last lines.
set -eu
lib=$(cd "$1" && pwd); mkdir -p "$2"; w=$(cd "$2" && pwd); shift 2
root=$(cd "$(dirname "$0")/../../../.." && pwd); gen=${VB_CASES:-$root/target/mac-cases/release/vb-mac-cases}
[ $# -gt 0 ] || set -- $(cd "$root/mac/blood-ffi/broken" && ls *.txt | sed 's/\.txt$//' | grep -v '^threads$')
for part in "$@"; do for seed in ${SEEDS:-1 2}; do
    "$gen" $seed 1 "$part" > "$w/cases"
    for d in own clang; do
        [ -s "$w/$d-$part$seed" ] && ! grep -q FAILED "$w/$d-$part$seed" && continue
        timeout ${LIMIT:-14400} $QEMU "$lib/$d/test" < "$w/cases" > "$w/$d-$part$seed.part" 2>&1 || echo "FAILED $?" >> "$w/$d-$part$seed.part"
        mv "$w/$d-$part$seed.part" "$w/$d-$part$seed"; echo "$part $seed $d: $(grep -E 'wrong$|FAILED' "$w/$d-$part$seed" | tail -1)"
    done
done; done
