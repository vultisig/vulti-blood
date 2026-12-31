#!/bin/sh
# Builds blood/seal3 (release) as the static library this crate links.
# The compiler is release/pins' (scripts/compiler.sh).
#
#   target/m-seal3/blood/libvs3_seal3.a
#
# VS3_PKG=<dir> builds another copy of the package (the deliberately broken
# ones of the report) into VS3_OUT=<dir>.
set -eu
cd "$(dirname "$0")/.."
PATH="$PATH:$HOME/.blood/bin"
export PATH BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1
scripts/compiler.sh harness-seal3   # release/pins' compiler and no other (VB_BLOOD=<version>: a trial)
if [ -z "${VS3_PKG:-}" ]; then harness-seal3/sync-copies.sh --check; fi
out=${VS3_OUT:-$(pwd)/target/m-seal3/blood}
mkdir -p "$out"
cd "${VS3_PKG:-blood/seal3}"
blood build seal3 --release --emit staticlib --emit-header "$out/vs3.h" -o "$out/libvs3_seal3.a"
ls -l "$out"
