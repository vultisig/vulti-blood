#!/bin/sh
# The comparison with simple-dns: run.sh SCRATCH [ROUNDS], both back ends, two
# seeds each, at the same time (about 30 s with 40,000). `blood` is the one on
# PATH (reports/fork/upstream-0.0.23/use.sh).
set -eu
mkdir -p "$1"; out=$(cd "$1" && pwd); rounds=${2:-40000}
cd "$(dirname "$0")"
one() {
    VN_BACK_END=$1 ./build-blood.sh "$out/$1" >"$out/$1.log" 2>&1 || { cat "$out/$1.log"; return 1; }
    VN_LIB=$out/$1 CARGO_TARGET_DIR=$out/t-$1 cargo build --offline --locked --release -q
    "$out/t-$1/release/vn-bonjour" 1 "$rounds" >"$out/$1-1.txt" & a=$!
    "$out/t-$1/release/vn-bonjour" 2 "$rounds" >"$out/$1-2.txt" & b=$!
    r=0; wait $a || r=1; wait $b || r=1
    for s in 1 2; do sed "s/^/$1: /" "$out/$1-$s.txt"; done
    return $r
}
one builtin & x=$!
one clang & y=$!
r=0; wait $x || r=1; wait $y || r=1
exit $r
