#!/bin/sh
# count.sh <blood> <folder for the result>: instructions of `pairs_mask` for arm64 Linux, with each back end
set -eu
b=$1; mkdir -p "$2"; o=$(cd "$2" && pwd); cd "$(dirname "$0")"; "$b" --version
for be in built-in clang; do
    if [ $be = clang ]; then export BLOOD_RELEASE_CC=clang; else unset BLOOD_RELEASE_CC; fi
    "$b" build pairs --release --emit staticlib --target aarch64-linux-gnu -o "$o/$be.a" > "$o/$be.log" 2>&1 || { tail -3 "$o/$be.log"; exit 1; }
    ${OBJDUMP:-llvm-objdump} -d --no-show-raw-insn "$o/$be.a" | awk -v n=$be '/^[0-9a-f]+ </ { p = $2 ~ /pairs_mask/ }
        p && /^ *[0-9a-f]+:/ { i++; if ($2 ~ /^umov/) u++; if ($0 ~ /mov(\.b)?\tv[0-9]+(\.b)?\[/) m++ }
        END { print n ": " i + 0 " instructions, " u + 0 " umov, " m + 0 " lane inserts" }'
done
