#!/bin/sh
# Builds, watches and lists one port (reports/crypto/linux-ct-primitives.md).
#   harness/ct/run.sh <keys|mlkem|mldsa|frost|p256|p384> <output dir> [library dir]
# Without a library dir: the library harness/<port>/build-blood.sh built.
# Writes <port>-taint.txt, <port>-static.txt and <port>-residue.txt.
# Linux x86-64 with valgrind and objdump.
set -eu
port=$1; mkdir -p "$2"; out=$(cd "$2" && pwd)
cd "$(dirname "$0")"
target=${CARGO_TARGET_DIR:-$PWD/../../target/m-ct-$port}
if [ $# -gt 2 ]; then
    lib=$(cd "$3" && pwd)
    export VK_BLOOD_LIB_DIR="$lib" VB_MLKEM_LIB_DIR="$lib" VD_BLOOD_LIB_DIR="$lib" VF_BLOOD_LIB_DIR="$lib" VP_BLOOD_LIB_DIR="$lib" VQ_BLOOD_LIB_DIR="$lib"
fi
CARGO_TARGET_DIR=$target cargo build --offline --locked --release --features "$port" 2>"$out/$port-build.log" || { tail -20 "$out/$port-build.log"; exit 1; }
python3 -I tools/taint.py "$target/release/vct" "${VCT_SIDE:-blood}" >"$out/$port-taint.txt"
python3 -I tools/static_x86.py "$target/release/vct" "$port" "$out/$port-taint.txt" --unread >"$out/$port-static.txt"
"$target/release/vct" residue >"$out/$port-residue.txt"
