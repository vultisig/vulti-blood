#!/bin/sh
# Builds a Blood pqid package (release) as the static library this crate
# links, and as a cdylib for its size.
#   build-blood.sh [package dir] [output dir]
# Defaults: ../blood/pqid and ../target/m-pqid/blood.
set -eu
root=$(cd "$(dirname "$0")/.." && pwd)
PATH="$PATH:$HOME/.blood/bin"
export PATH BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1
"$root/scripts/compiler.sh" harness-pqid   # release/pins' compiler and no other (VB_BLOOD=<version>: a trial)
src=${1:-"$root/blood/pqid"}
out=${2:-"$root/target/m-pqid/blood"}
# The ML-DSA underneath is a copy: refuse a stale one.
[ "$src" != "$root/blood/pqid" ] || "$src/sync-mldsa.sh" --check
# The archive in a directory of its own: with both in one, ld takes the .dylib.
mkdir -p "$out/static"
cd "$src"
blood build pqid --release --emit staticlib --emit-header "$out/vq_pqid.h" -o "$out/static/libvq_pqid.a"
blood build pqid --release --emit cdylib -o "$out/libvq_pqid.dylib"
ls -l "$out" "$out/static"
