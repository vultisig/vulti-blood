#!/bin/sh
# Builds a Blood ML-DSA package (release) as the static library this crate
# links, and as a cdylib for its size and disassembly.
#   build-blood.sh [package dir] [output dir]
# Defaults: ../../blood/mldsa and ../../target/m-mldsa/blood.
set -eu
root=$(cd "$(dirname "$0")/../.." && pwd)
PATH="$PATH:$HOME/.blood/bin"
export PATH BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1
echo "blood: $(command -v blood), $(blood --version)" >&2   # the caller's, else the installed one; the hash tells the fork from upstream's
# The build hash differs per platform; version and store vintage must match.
want=$(sed 's/(#[0-9a-f]*, /(/' "$root/BLOOD_VERSION")
have=$(blood --version | sed 's/(#[0-9a-f]*, /(/')
[ "$want" = "$have" ] || case "$have" in
    "blood ${VB_BLOOD:-none} "*) ;;
    *) echo "this is '$have', pinned is '$want': VB_BLOOD=<version> to build with it" >&2; exit 1 ;;
esac
src=${1:-"$root/blood/mldsa"}
out=${2:-"$root/target/m-mldsa/blood"}
# The archive in a directory of its own: with both in one, ld takes the .dylib.
mkdir -p "$out/static"
cd "$src"
blood build mldsa --release --emit staticlib --emit-header "$out/vd_mldsa.h" -o "$out/static/libvd_mldsa.a"
blood build mldsa --release --emit cdylib -o "$out/libvd_mldsa.dylib"
ls -l "$out" "$out/static"
