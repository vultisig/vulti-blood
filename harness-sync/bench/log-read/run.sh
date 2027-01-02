#!/bin/sh
# Where the time of reading a log goes: each step by itself, 1,000 and 10,000 made-up records of 3 KB of hex. harness-sync/bench/log-read/run.sh <a new folder>
set -eu
here=$(cd "$(dirname "$0")" && pwd); mkdir "$1"; t=$(cd "$1" && pwd); cp "$here"/../../../blood/sync/*.blood "$t/"; rm -f "$t"/*_tests.blood; cp "$here/parts.blood" "$t/"
cd "$t"; BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1 blood build sync --release --emit staticlib --emit-header "$t/vy.h" -o "$t/libvy_sync.a" > "$t/log" 2>&1 || { tail -5 "$t/log"; exit 1; }
cc -O2 -I"$t" "$here/parts.c" "$t/libvy_sync.a" -o "$t/parts" -lm -lpthread -ldl; for i in 1 2 3; do "$t/parts"; done
