#!/bin/bash
# run.sh <blood> <std-store>
export BLOOD_STD_STORE=$2 BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1; $1 --version; cd "$(dirname "$0")"; W=$(mktemp -d); cp package.blood lib.blood host.c "$W"; cd "$W"
for cc in libllvm clang; do export BLOOD_CACHE_DIR=$(mktemp -d); BLOOD_RELEASE_CC=$cc $1 build . --release --emit staticlib --emit-header h.h -o x.a 2>&1 | grep -v ^ok; echo "== $cc"; clang -O1 host.c x.a -lm -lpthread -ldl -o x && for h in 0 1 2; do ./x $h; done; done
