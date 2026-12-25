#!/bin/sh
# Builds a Blood pqid package (release) as the static library this crate
# links, and as a cdylib for its size.
#   build-blood.sh [package dir] [output dir]
# Defaults: ../blood/pqid and ../target/m-pqid/blood.
set -eu
root=$(cd "$(dirname "$0")/.." && pwd)
PATH="$HOME/.blood/bin:$PATH"
export PATH BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1
# The build hash differs per platform; version and store vintage must match.
want=$(sed 's/(#[0-9a-f]*, /(/' "$root/BLOOD_VERSION")
have=$(blood --version | sed 's/(#[0-9a-f]*, /(/')
[ "$want" = "$have" ] || { echo "installed '$have', pinned '$want'" >&2; exit 1; }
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
