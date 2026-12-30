#!/bin/sh
# Speed of blood/sites beside vulti-core's sites.rs, each side in a loop of its
# own. BLOOD_RELEASE_CC=clang builds the Blood side with clang.
#   harness/siterules/bench.sh <scratch folder>
set -eu
here=$(cd "$(dirname "$0")" && pwd)
mkdir -p "$1/sites"; out=$(cd "$1" && pwd)
rm -f "$out"/sites/*.blood
cp "$here"/../../blood/sites/*.blood "$here/bench/bench.blood" "$out/sites/"
sed -i.old 's/symbols: \[/symbols: ["vsb_*", /' "$out/sites/package.blood"; rm "$out/sites/package.blood.old"
VS_SRC=$out/sites VS_OUT=$out/lib "$here/build-blood.sh" > "$out/build.txt" 2>&1 || { cat "$out/build.txt" >&2; exit 1; }
cd "$here"
VS_BLOOD_LIB_DIR=$out/lib CARGO_TARGET_DIR=${CARGO_TARGET_DIR:-$here/../../target/m-siterules}/bench \
    cargo run --offline --locked --release -q --features bench --bin bench
