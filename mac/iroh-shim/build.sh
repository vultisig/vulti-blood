#!/bin/sh
# iroh's transport for the hybrid app: vulti's own crates/vulti-net, unchanged, as one static library.
#
#   build.sh CHECKOUT_OF_VULTI OUT [--target aarch64-apple-darwin]
#
#   OUT/libvulti_net.a   OUT/Headers/vulti_net.h, module.modulemap (CVultiNet)
#
# Into the app: OUT = <checkout>/bindings/ios/CVultiNet/macos (git ignores it), then link.patch; steps in reports/handoff/mac/iroh-shim.md.
# Nothing of the crate is copied to vulti-blood: it is the app's own, and this stops if it is not the one of 3f6bfc16.
# Crates and versions: its Cargo.lock's and no other (--locked; --offline too with CARGO_NET_OFFLINE=true).
set -eu
bc=; [ "$(uname)" != Darwin ] || bc=--no-llvm-bc   # Xcode's nm is older than Rust's LLVM and stops at the bitcode beside the code
here=$(cd "$(dirname "$0")" && pwd)
[ $# -ge 2 ] || { echo "usage: build.sh CHECKOUT_OF_VULTI OUT [--target T]" >&2; exit 2; }
from=$(cd "$1" && pwd); crate=$from/crates/vulti-net; mkdir -p "$2"; out=$(cd "$2" && pwd); shift 2
target=
[ $# -eq 0 ] || { [ "$1" = --target ] && target=$2; } || { echo "build: what is $1?" >&2; exit 2; }
tree=$(git -C "$from" rev-parse HEAD:crates/vulti-net)
[ "$tree" = 602d7c8f1673d97e2e8bcb51e8e29b3c474e06b4 ] || { echo "build: crates/vulti-net is not the one of 3f6bfc16 ($tree)" >&2; exit 1; }
[ -z "$(git -C "$from" status --porcelain -- crates/vulti-net)" ] || { echo "build: crates/vulti-net has uncommitted changes" >&2; exit 1; }
# As vulti's scripts/build-vulti-net.sh sets it. The app's own floor is 14.4: a library may ask for less.
export MACOSX_DEPLOYMENT_TARGET=14.0
cargo build --release --locked --lib --manifest-path "$crate/Cargo.toml" ${target:+--target "$target"}
mkdir -p "$out/Headers"
cp "${CARGO_TARGET_DIR:-$crate/target}/${target:+$target/}release/libvulti_net.a" "$out/"
cp "$crate/include/vulti_net.h" "$crate/include/module.modulemap" "$out/Headers/"
# Every function of the header, in the library and in the list Iroh.swift was read for; no other vn_ one.
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
grep -oE '\bvn_[a-z_]+\(' "$out/Headers/vulti_net.h" | tr -d '(' | sort -u > "$tmp/declared"
{ nm -g $bc "$out/libvulti_net.a" 2>/dev/null || true; } | awk '$2 == "T" { sub(/^_/, "", $3); if ($3 ~ /^vn_/) print $3 }' | sort -u > "$tmp/exported"
diff "$tmp/declared" "$tmp/exported"
diff "$here/symbols.txt" "$tmp/exported"
echo "build: $(wc -l < "$tmp/exported" | tr -d ' ') functions, $(wc -c < "$out/libvulti_net.a" | tr -d ' ') bytes, $(cargo --version)"
