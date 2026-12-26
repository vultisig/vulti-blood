#!/bin/sh
# Writes the IR that Blood hands to LLVM for every package under blood/, as its
# release library is built, one folder a package. The miscompile's pass runs before LLVM and
# leaves marks in this text; scan_ir.py finds them.
#   emit_all.sh OUT [TARGET] [BLOOD]     OUT: a new folder; TARGET: a triple
set -u
root=$(cd "$(dirname "$0")/../.." && pwd)
mkdir -p "$1"; out=$(cd "$1" && pwd); target=${2:-x86_64-unknown-linux-gnu}; blood=${3:-blood}
export BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1 BLOOD_CACHE_DIR=$out/.cache
one() {
    dir=$1; name=$(echo "${dir#"$root"/blood/}" | tr / _)
    entry=$(sed -n 's/^ *entry: *"\([^"]*\)".*/\1/p' "$dir/package.blood" | head -1)
    [ -n "$entry" ] || entry=$(sed -n 's/^ *name: *"\([^"]*\)".*/\1/p' "$dir/package.blood" | head -1)
    # a program has an entry; a library needs the hidden --emit-ir (reports/fork/read-optimized-code.md)
    if grep -q '^ *entry:' "$dir/package.blood"; then kind="--emit ir"; else kind="--emit staticlib --emit-ir"; fi
    if (cd "$dir" && "$blood" build "$entry" --release $kind --target "$target" -o "$out/$name") >"$out/$name.log" 2>&1
    then echo "ok   $name $(ls "$out/$name" | grep -c '\.ll$') shards"
    else echo "FAIL $name: $(grep -m1 -E 'error|rejected|refused|usage' "$out/$name.log")"
    fi
}
n=0
for p in $(find "$root/blood" -name package.blood -not -path '*/.blood/*' | sort); do
    one "$(dirname "$p")" &
    n=$((n + 1)); [ $((n % ${JOBS:-3})) -ne 0 ] || wait
done
wait
