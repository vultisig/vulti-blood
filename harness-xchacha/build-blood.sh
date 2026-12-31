#!/bin/sh
# Builds blood/xchacha (release) as the static library this crate links, and
# as a cdylib for its size. The compiler is release/pins' (scripts/compiler.sh).
set -eu
cd "$(dirname "$0")/.."
PATH="$PATH:$HOME/.blood/bin"
export PATH BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1
scripts/compiler.sh harness-xchacha   # release/pins' compiler and no other (VB_BLOOD=<version>: a trial)
out=$(pwd)/target/m-xchacha/blood
mkdir -p "$out"
cd blood/xchacha
blood build xchacha --release --emit staticlib --emit-header "$out/vx.h" -o "$out/libvx_xchacha.a"
mkdir -p "$out/dylib"
# In a folder of its own: beside the .a the linker would take it instead.
blood build xchacha --release --emit cdylib -o "$out/dylib/libvx_xchacha.dylib"
ls -l "$out" "$out/dylib"
