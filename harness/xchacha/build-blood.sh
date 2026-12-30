#!/bin/sh
# Builds blood/xchacha (release) as the static library this crate links, and
# as a cdylib for its size. Blood must be installed already (../../BLOOD_VERSION).
set -eu
cd "$(dirname "$0")/../.."
PATH="$PATH:$HOME/.blood/bin"
export PATH BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1
echo "blood: $(command -v blood), $(blood --version)" >&2   # the caller's, else the installed one; the hash tells the fork from upstream's
# The build hash differs per platform; version and store vintage must match.
want=$(sed 's/(#[0-9a-f]*, /(/' BLOOD_VERSION)
have=$(blood --version | sed 's/(#[0-9a-f]*, /(/')
[ "$want" = "$have" ] || case "$have" in
    "blood ${VB_BLOOD:-none} "*) ;;
    *) echo "this is '$have', pinned is '$want': VB_BLOOD=<version> to build with it" >&2; exit 1 ;;
esac
out=$(pwd)/target/m-xchacha/blood
mkdir -p "$out"
cd blood/xchacha
blood build xchacha --release --emit staticlib --emit-header "$out/vx.h" -o "$out/libvx_xchacha.a"
mkdir -p "$out/dylib"
# In a folder of its own: beside the .a the linker would take it instead.
blood build xchacha --release --emit cdylib -o "$out/dylib/libvx_xchacha.dylib"
ls -l "$out" "$out/dylib"
