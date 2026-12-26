#!/bin/bash
# run.sh <blood> <std-store>: on a compiler without the list the sentences about zeroing must fail
export BLOOD_STD_STORE=$2 BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1; $1 --version; cd "$(dirname "$0")"; W=$(mktemp -d)
for cc in libllvm clang; do export BLOOD_CACHE_DIR=$(mktemp -d); cp package.blood lib.blood "$W"; echo "== $cc"
(cd "$W"; BLOOD_RELEASE_CC=$cc $1 build . --release --emit staticlib -o x.a 2>&1 | grep -v ^ok | head -20); clang -O1 host.c "$W/x.a" -lm -lpthread -ldl -o "$W/x" && "$W/x"; done
