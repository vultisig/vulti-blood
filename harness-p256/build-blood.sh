#!/bin/sh
# Builds blood/p256 (release) as the static library this crate links, and as
# a cdylib for its size. Blood must be installed already (../BLOOD_VERSION).
# VP_SRC names another copy of the package (the broken copies of the
# harness's self-test), VP_OUT where its library goes.
set -eu
cd "$(dirname "$0")/.."
PATH="$HOME/.blood/bin:$PATH"
export PATH BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1
# The build hash differs per platform; version and store vintage must match.
want=$(sed 's/(#[0-9a-f]*, /(/' BLOOD_VERSION)
have=$(blood --version | sed 's/(#[0-9a-f]*, /(/')
[ "$want" = "$have" ] || { echo "installed '$have', pinned '$want'" >&2; exit 1; }
out=${VP_OUT:-$(pwd)/target/m-p256/blood}
src=${VP_SRC:-$(pwd)/blood/p256}
mkdir -p "$out"
cd "$src"
blood build p256 --release --emit staticlib --emit-header "$out/vp.h" -o "$out/libvp_p256.a"
mkdir -p "$out/dylib"
# In a folder of its own: beside the .a the linker would take it instead.
blood build p256 --release --emit cdylib -o "$out/dylib/libvp_p256.dylib"
ls -l "$out" "$out/dylib"
