#!/bin/sh
# Builds blood/frost (release) as the static library this crate links, and
# as a cdylib for its size. The compiler is release/pins' (scripts/compiler.sh).
set -eu
cd "$(dirname "$0")/.."
PATH="$PATH:$HOME/.blood/bin"
export PATH BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1
scripts/compiler.sh harness-frost   # release/pins' compiler and no other (VB_BLOOD=<version>: a trial)
out=$(pwd)/target/m-frost/blood
mkdir -p "$out"
cd blood/frost
blood build frost --release --emit staticlib --emit-header "$out/vf.h" -o "$out/libvf_frost.a"
mkdir -p "$out/dylib"
# In a folder of its own: beside the .a the linker would take it instead.
blood build frost --release --emit cdylib -o "$out/dylib/libvf_frost.dylib"
ls -l "$out" "$out/dylib"
