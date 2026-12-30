#!/bin/sh
# Speed of the site rules of blood/quick (sites.blood) beside vulti-core's, and
# of what else is too short to time through the harness's own buffers.
#   harness/quick/bench-hosts.sh <scratch folder>
# VQ_SITES names another sites.blood, to compare two states of it.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
mkdir -p "$1/quick"
out=$(cd "$1" && pwd)
rm -f "$out"/quick/*.blood
cp "$here"/../../blood/quick/*.blood "$here/bench/bench.blood" "$out/quick/"
[ -z "${VQ_SITES:-}" ] || cp "$VQ_SITES" "$out/quick/sites.blood"
sed -i.old 's/symbols: \[/symbols: ["vqb_*", /' "$out/quick/package.blood"
VQ_SRC=$out/quick VQ_OUT=$out/lib VQ_DYLIB=0 "$here/build-blood.sh" > "$out/build.txt" || { cat "$out/build.txt" >&2; exit 1; }
cd "$here"
VQ_BLOOD_LIB_DIR=$out/lib CARGO_TARGET_DIR=${CARGO_TARGET_DIR:-$here/../../target/m-quick/hosts} \
    cargo run --offline --locked --release --features hosts --bin hosts
