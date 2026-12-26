#!/bin/sh
# The finished arm64 code of every port, built-in back end: does LLVM read a vector of
# yes/no lanes as bits (`and` with a constant, then `addv`), which is where upstream 5140
# goes wrong? After a comparison (cmeq, cmhi, ...) the bits are what they should be; the wrong
# code has none. Prints the functions with a read that has no comparison before it. JOBS at a time (3).
#   arm64_code.sh OUT PACKAGE...     (packages as folders under blood/; default all)
#   arm64_code.sh --archive FILE...  (archives that are already built)
set -u
scan() {
    llvm-objdump -d --no-show-raw-insn "$2" | awk -v m="$1" '
        /^[0-9a-f]+ <.*>:$/ { fn = $2; fns++; a = 0; c = 0 }
        /[ \t]f?cm[a-z]*\tv/ { c = NR }
        /[ \t]and\tv/ { a = NR }
        /[ \t]addv\t[bh][0-9]/ { if (a && NR - a < 12) { if (c && a - c < 12) cmp++; else { hit[fn]++; n++ } } }
        END { printf "%s: %d functions, bit reads: %d after a comparison, %d not\n", m, fns, cmp, n; for (f in hit) print "    " f, hit[f] }'
}
if [ "$1" = --archive ]; then shift; for f in "$@"; do scan "$f" "$f"; done; exit; fi
root=$(cd "$(dirname "$0")/../.." && pwd); mkdir -p "$1"; out=$(cd "$1" && pwd); shift
export BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1 BLOOD_CACHE_DIR=$out/.cache BLOOD_RELEASE_CC=libllvm
[ $# -gt 0 ] || set -- $(cd "$root/blood" && grep -L '^ *entry:' */package.blood | xargs -n1 dirname)
one() {
    (cd "$root/blood/$1" && blood build "$1" --release --emit staticlib --target aarch64-unknown-linux-gnu -o "$out/$1.a") >"$out/$1.log" 2>&1 \
        || { echo "FAIL $1: $(grep -m1 error "$out/$1.log")"; return; }
    scan "$1" "$out/$1.a"
}
n=0
for m in "$@"; do one "$m" & n=$((n + 1)); [ $((n % ${JOBS:-3})) -ne 0 ] || wait; done; wait
