#!/bin/sh
# Builds the Blood modules as the C libraries the harness loads:
#   target/blood/libvb_usage.dylib   the usage seam (seam/usage.h)
#   target/blood/vb_usage.h          the header Blood writes for it
# Release build. Blood must be installed already (BLOOD_VERSION says which).
set -eu
cd "$(dirname "$0")/.."
PATH="$HOME/.blood/bin:$PATH"
export PATH

want=$(cat BLOOD_VERSION 2>/dev/null || true)
have=$(blood --version)
if [ -n "$want" ] && [ "$want" != "$have" ]; then
    echo "build-blood: installed '$have', pinned '$want' (BLOOD_VERSION)" >&2
    exit 1
fi

out=$(pwd)/target/blood
mkdir -p "$out"
cd blood/usage
blood build usage --release --emit cdylib --emit-header "$out/vb_usage.h" -o "$out/libvb_usage.dylib"
ls -l "$out/libvb_usage.dylib"
