#!/bin/bash
# Builds copies of blood/passkey with the compiler fork (reports/crypto/
# passkey-scrub.md) and this harness's programs on each.
#   build.sh <the fork's blood-dev> <work folder> <name> <mark.py's arguments...>
# BLOOD_CACHE_DIR and BLOOD_STD_STORE as reports/fork/read-optimized-code.md
# says; BLOOD_RELEASE_CC=clang and SCRUB_OPT=<level> are passed on;
# VPK_BLOOD_KIND=dylib makes shared libraries.
set -eu
dev=$1 work=$2 name=$3; shift 3
emit=staticlib lib=libvpk_passkey.a
[ "${VPK_BLOOD_KIND:-}" != dylib ] || { emit=cdylib lib=libvpk_passkey.so; }
here=$(cd "$(dirname "$0")" && pwd)
python3 -I "$here/mark.py" "$work/$name" "$@"
mkdir -p "$work/$name.lib"
(cd "$work/$name" && "$dev" build passkey --release ${SCRUB_OPT:+--opt "$SCRUB_OPT"} --emit $emit -o "$work/$name.lib/$lib") > "$work/$name.log" 2>&1 || { tail -15 "$work/$name.log"; echo "$name: does not build"; exit 1; }
cd "$here/.."
exec 9> "$work/lock"; flock 9  # one cargo target for all
VPK_BLOOD_LIB_DIR=$work/$name.lib CARGO_TARGET_DIR=$work/target cargo build --offline --release --bins >> "$work/$name.log" 2>&1
cp "$work/target/release/secrets" "$work/$name.secrets"
cp "$work/target/release/bench" "$work/$name.bench"
echo "$name: built"
