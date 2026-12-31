#!/bin/sh
# Builds blood/seal (release) as the static library this crate links.
# The compiler is release/pins' (scripts/compiler.sh).
#
#   target/m-seal/blood/libvs_seal.a
#
# VS_PKG=<dir> builds another copy of the package (the deliberately broken
# ones of the report) into VS_OUT=<dir>.
set -eu
cd "$(dirname "$0")/.."
PATH="$PATH:$HOME/.blood/bin"
export PATH BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1
scripts/compiler.sh harness-seal   # release/pins' compiler and no other (VB_BLOOD=<version>: a trial)
if [ -z "${VS_PKG:-}" ]; then harness-seal/sync-copies.sh --check; fi
out=${VS_OUT:-$(pwd)/target/m-seal/blood}
mkdir -p "$out"
cd "${VS_PKG:-blood/seal}"
blood build seal --release --emit staticlib --emit-header "$out/vs.h" -o "$out/libvs_seal.a"
ls -l "$out"
