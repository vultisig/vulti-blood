#!/bin/sh
# The places of blood/quick where a branch or an address depends on the device
# key, with each of the two compilers Blood builds a release with. Needs valgrind.
#   harness/quick/tools/taint.sh <scratch folder> [package dir]
set -eu
here=$(cd "$(dirname "$0")" && pwd)
mkdir -p "$1"; out=$(cd "$1" && pwd)
src=${2:-$here/../../../blood/quick}
for cc in own clang; do
    if [ $cc = clang ]; then export BLOOD_RELEASE_CC=clang; else unset BLOOD_RELEASE_CC; fi
    VQ_SRC=$src VQ_OUT=$out/$cc VQ_DYLIB=0 "$here/../build-blood.sh" > "$out/$cc.build"
    cc -O1 -o "$out/taint-$cc" "$here/taint.c" "$out/$cc/libvq_quick.a" -lpthread -lm -ldl
    valgrind -q --error-limit=no --num-callers=6 "$out/taint-$cc" > "$out/$cc.txt" 2>&1 || { cat "$out/$cc.txt"; exit 1; }
    echo "== $cc: $(grep -v '^==' "$out/$cc.txt")"
    # Each report's kind and the two functions it is in.
    awk '/depends on uninit|Use of uninit|points to uninit/ { kind = /[Ju]mp/ ? "branch" : "value or address" }
         /at 0x/ { split($4, a, "$"); f = $4 } /by 0x/ && f != "" { print kind ": " f " <- " $4; f = "" }' "$out/$cc.txt" |
        sed -E 's/blood\$quick_//g; s/\$[0-9a-f]{32}//g' | sort | uniq -c
done
