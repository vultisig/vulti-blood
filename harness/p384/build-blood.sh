#!/bin/sh
# Builds blood/p384 (release) as the static library this crate links, and as
# a cdylib for its size. Blood must be installed already (../../BLOOD_VERSION).
# VQ_SRC names another copy of the package (the broken copies of the
# harness's self-test), VQ_OUT where its library goes.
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
out=${VQ_OUT:-$(pwd)/target/m-p384/blood}
src=${VQ_SRC:-$(pwd)/blood/p384}
mkdir -p "$out"
cd "$src"
blood build p384 --release --emit staticlib --emit-header "$out/vq.h" -o "$out/libvq_p384.a"
mkdir -p "$out/dylib"
# In a folder of its own: beside the .a the linker would take it instead.
blood build p384 --release --emit cdylib -o "$out/dylib/libvq_p384.dylib"
ls -l "$out" "$out/dylib"
