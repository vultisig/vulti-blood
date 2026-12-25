#!/bin/sh
# Builds blood/frost (release) as the static library this crate links, and
# as a cdylib for its size. Blood must be installed already (../BLOOD_VERSION).
set -eu
cd "$(dirname "$0")/.."
PATH="$HOME/.blood/bin:$PATH"
export PATH BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1
# The build hash differs per platform; version and store vintage must match.
want=$(sed 's/(#[0-9a-f]*, /(/' BLOOD_VERSION)
have=$(blood --version | sed 's/(#[0-9a-f]*, /(/')
[ "$want" = "$have" ] || { echo "installed '$have', pinned '$want'" >&2; exit 1; }
out=$(pwd)/target/m-frost/blood
mkdir -p "$out"
cd blood/frost
blood build frost --release --emit staticlib --emit-header "$out/vf.h" -o "$out/libvf_frost.a"
mkdir -p "$out/dylib"
# In a folder of its own: beside the .a the linker would take it instead.
blood build frost --release --emit cdylib -o "$out/dylib/libvf_frost.dylib"
ls -l "$out" "$out/dylib"
