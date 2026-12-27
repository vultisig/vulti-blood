#!/bin/sh
# on-watch.sh ABI PLAY RUST.so BLOOD.so RECORD     on a real watch by adb: the recorded calls played to both libraries, by turns, five times.
# PLAY: the folder of `play.sh build ABI`. Prints each of the watch's calls: the middle of the five means, microseconds, and Blood / Rust.
# Everything goes to /data/local/tmp/wear and is removed again; no app is touched. The record holds test vaults only.
set -eu
here=$(cd "$(dirname "$0")" && pwd); abi=$1 play=$2 rust=$3 blood=$4 rec=$5; d=/data/local/tmp/wear; t=$(mktemp -d)
echo "watch: $(adb shell getprop ro.product.model | tr -d '\r'), Android $(adb shell getprop ro.build.version.release | tr -d '\r'), $(adb shell getprop ro.product.cpu.abilist | tr -d '\r'), $(adb shell uname -m | tr -d '\r')"
adb shell "rm -rf $d; mkdir -p $d"; adb push "$play/replay" "$play/random.so" "$rec" $d/ > /dev/null; adb push "$rust" $d/rust.so > /dev/null; adb push "$blood" $d/blood.so > /dev/null
for i in 1 2 3 4 5; do for x in rust blood; do
    adb shell "cd $d && rm -f said && TWIN_OUT=$d/said LD_PRELOAD=$d/random.so ./replay $d/$x.so $d/$(basename "$rec") > log 2>&1; tail -1 log 1>&2; cat said" > "$t/$x$i" 2>> "$t/log"
done; done
adb shell "rm -rf $d"; sort "$t/log" | uniq -c
python3 - "$t" "$here/../../wear/calls.txt" "$abi" <<'P'
import sys, re
t, calls, unit = sys.argv[1], open(sys.argv[2]).read().split(), 100 if sys.argv[3] == "armeabi-v7a" else 1
def runs(x):
    out = []
    for i in range(1, 6):
        d = {}
        for l in open(f"{t}/{x}{i}"):
            f = l.rstrip("\r\n").split("\t")
            if len(f) == 6 and not l.startswith("WRONG"): d[f[0][20:]] = (int(f[1]), int(f[3]), float(f[5]) * unit)
        out.append(d)
    return out
R, B = runs("rust"), runs("blood"); over = wrong = 0; a = b = 0.0
print("| Call | Calls | Rust, µs | Blood, µs | Blood / Rust |\n|---|--:|--:|--:|--:|")
for c in calls:
    n = R[0][c][0]; x, y = (sorted(r[c][2] for r in s)[2] for s in (R, B)); wrong += sum(r[c][1] for r in B); over += y > x; a += n * x; b += n * y
    print(f"| {c} | {n} | {x:.1f} | {y:.1f} | {y / x if x else 0:.2f} |")
print(f"all, as often as the tests make them: {b / a:.2f}; {over} over 1.00; {wrong} answers of Blood other than the Rust's")
P
rm -rf "$t"
