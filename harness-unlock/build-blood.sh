#!/bin/sh
# Builds blood/unlock (release) as the static library this crate links.
# The compiler is release/pins' (scripts/compiler.sh).
#
#   target/m-unlock/blood/libvun_unlock.a
#
# VUN_PKG=<dir> builds another copy of the package (the deliberately broken
# ones of the report) into VUN_OUT=<dir>.
set -eu
cd "$(dirname "$0")/.."
PATH="$PATH:$HOME/.blood/bin"
export PATH BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1
scripts/compiler.sh harness-unlock   # release/pins' compiler and no other (VB_BLOOD=<version>: a trial)
if [ -z "${VUN_PKG:-}" ]; then harness-unlock/sync-copies.sh --check; fi
out=${VUN_OUT:-$(pwd)/target/m-unlock/blood}
mkdir -p "$out"
cd "${VUN_PKG:-blood/unlock}"
blood build unlock --release --emit staticlib --emit-header "$out/vun.h" -o "$out/libvun_unlock.a"
ls -l "$out"
# The optimiser once left the stack overwriting out (reports/crypto/unlock.md).
if command -v objdump >/dev/null && [ "$(uname)" = Linux ] && [ -z "${VUN_PKG:-}" ]; then
    python3 -I "$OLDPWD/harness-unlock/tools/overwrite.py" "$out/libvun_unlock.a"
fi
