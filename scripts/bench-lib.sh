#!/bin/sh
# The library a module's `speed` benchmark loads: a copy of blood/<module> with
# harness-<module>/bench/bench.blood beside it, whose exports (vbb_*) loop over
# one operation each. Built apart, so that no measuring changes the library
# that is checked for wipes (reports/handoff/cloud/BLOOD-SPEED.md).
#   scripts/bench-lib.sh <module> <folder>      VB_BACK_END=builtin: Blood's own LLVM, not clang
#   VB_BENCH_LIB=<folder>/lib<module>.so cargo run --release -p vb-<module> --bin <module>-speed
# VB_SRC=<folder> takes another state of the package.
set -eu
m=$1
mkdir -p "$2"
out=$(cd "$2" && pwd)
cd "$(dirname "$0")/.."
root=$(pwd)
PATH="$PATH:$HOME/.blood/bin"
export PATH
echo "blood: $(command -v blood), $(blood --version)" >&2   # the caller's, else the installed one; the hash tells the fork from upstream's
src=${VB_SRC:-blood/$m}
rm -rf "$out/src-$m"
mkdir -p "$out/src-$m/$m"
cp -R "$src/." "$out/src-$m/$m/"
rm -f "$out/src-$m/$m"/*_tests.blood
cp "harness-$m/bench/bench.blood" "$out/src-$m/$m/"
sed -i.old 's/symbols: \[/symbols: ["vbb_*", /' "$out/src-$m/$m/package.blood"
cd "$out/src-$m/$m"
if [ "${VB_BACK_END:-clang}" = builtin ]; then
    exec "$root/scripts/builtin-lib.sh" . "$m" "$out/lib$m.so"
fi
blood build "$m" --release --emit cdylib ${VB_SYMBOLS:+--symbols} -o "$out/lib$m.so"
