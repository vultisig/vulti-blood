#!/bin/sh
set -eu
here=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$here/../../.." && pwd)
scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT
cd "$scratch"
export BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1 VB_MLKEM_LIB_DIR="$scratch"
cp -R "$root/blood/mlkem" .
echo 'Workspace { members: ["."] }' >mlkem/workspace.blood
mkdir src
cp "$root"/harness-mlkem/Cargo.* "$root"/harness-mlkem/build.rs .
cp "$root"/harness-mlkem/src/lib.rs src/
cp "$here/compare.rs" src/main.rs
blood --version
(cd mlkem && blood build mlkem --release --emit staticlib -o "$scratch/libvb_mlkem.a")
PATH="$PATH:${CARGO_HOME:-$HOME/.cargo}/bin" cargo run --quiet --offline --locked --release
