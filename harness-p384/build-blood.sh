#!/bin/sh
# Builds blood/p384 (release) as the static library this crate links, and as
# a cdylib for its size. The compiler is release/pins' (scripts/compiler.sh).
# VQ_SRC names another copy of the package (the broken copies of the
# harness's self-test), VQ_OUT where its library goes.
set -eu
cd "$(dirname "$0")/.."
PATH="$PATH:$HOME/.blood/bin"
export PATH BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1
scripts/compiler.sh harness-p384   # release/pins' compiler and no other (VB_BLOOD=<version>: a trial)
out=${VQ_OUT:-$(pwd)/target/m-p384/blood}
src=${VQ_SRC:-$(pwd)/blood/p384}
mkdir -p "$out"
cd "$src"
blood build p384 --release --emit staticlib --emit-header "$out/vq.h" -o "$out/libvq_p384.a"
mkdir -p "$out/dylib"
# In a folder of its own: beside the .a the linker would take it instead.
blood build p384 --release --emit cdylib -o "$out/dylib/libvq_p384.dylib"
ls -l "$out" "$out/dylib"
