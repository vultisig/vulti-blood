#!/bin/sh
# Builds blood/pairing (release) as the static library this crate links.
# The compiler is release/pins' (scripts/compiler.sh).
#
#   target/m-pairing/blood/libvpr_pairing.a
#
# VPR_PKG=<dir> builds another copy of the package (the deliberately broken
# ones of the report) into VPR_OUT=<dir>.
set -eu
cd "$(dirname "$0")/.."
PATH="$PATH:$HOME/.blood/bin"
export PATH BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1
scripts/compiler.sh harness-pairing   # release/pins' compiler and no other (VB_BLOOD=<version>: a trial)
if [ -z "${VPR_PKG:-}" ]; then harness-pairing/sync-copies.sh --check; fi
out=${VPR_OUT:-$(pwd)/target/m-pairing/blood}
mkdir -p "$out"
cd "${VPR_PKG:-blood/pairing}"
blood build pairing --release --emit staticlib --emit-header "$out/vpr.h" -o "$out/libvpr_pairing.a"
ls -l "$out"
