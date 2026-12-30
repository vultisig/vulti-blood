#!/bin/sh
# Speed of what a module over the seam does in under a microsecond, beside the
# Rust: looped inside a library of its own, harness/<module>/bench/bench.blood
# beside a copy of the package. VB_BACK_END=builtin: Blood's own LLVM, not clang.
#   crypto-seam/bench-small.sh <module> <scratch folder>
set -eu
cd "$(dirname "$0")/.."
PATH="$HOME/.blood/bin:$PATH"; export PATH
m=$1; mkdir -p "$2/$m"; out=$(cd "$2" && pwd)
rm -f "$out/$m"/*.blood
cp -R "blood/$m/." "harness/$m/bench/bench.blood" "$out/$m/"
sed -i.old 's/symbols: \[/symbols: ["vbb_*", /' "$out/$m/package.blood"; rm "$out/$m/package.blood.old"
ext=so; [ "$(uname -s)" != Darwin ] || ext=dylib
if [ "${VB_BACK_END:-clang}" = builtin ]; then
    VB_LINK=$(pwd)/target/crypto/libvulti_crypto.$ext scripts/builtin-lib.sh "$out/$m" "$m" "$out/small-$m.$ext" > "$out/$m.txt" 2>&1 || { cat "$out/$m.txt" >&2; exit 1; }
else (cd "$out/$m" && blood build "$m" --release --emit cdylib -o "$out/small-$m.$ext" > "$out/$m.txt" 2>&1) || { cat "$out/$m.txt" >&2; exit 1; }
fi
VB_SMALL_LIB="$out/small-$m.$ext" cargo run --offline --locked --release -q -p "vb-$m" --bin small
