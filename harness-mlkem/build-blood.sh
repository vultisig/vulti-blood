#!/bin/sh
# Builds blood/mlkem as the static library the harness links, the shared
# library whose size is reported, and the LLVM IR that is inspected.
set -eu
root=$(cd "$(dirname "$0")/.." && pwd)
PATH="$HOME/.blood/bin:$PATH"
export PATH BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1
out="$root/target/m-mlkem/blood"
# The archive in a directory of its own: with both in one, ld takes the .dylib.
mkdir -p "$out/static"
cd "$root/blood/mlkem"
blood build mlkem --release --emit staticlib --emit-header "$out/vb_mlkem.h" -o "$out/static/libvb_mlkem.a"
blood build mlkem --release --emit cdylib -o "$out/libvb_mlkem.dylib"
ls -l "$out" "$out/static"
