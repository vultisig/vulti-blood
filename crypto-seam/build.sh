#!/bin/sh
# Builds the Rust side of the reverse seam as the C library the Blood
# packages here link (their package.blood names target/crypto):
#   target/crypto/libvulti_crypto.dylib    with the test mode (harnesses,
#                                          `blood test`; never ships)
# A Blood library records the path it is found at, so harness and library
# share one copy of it, and with it one handle table.
set -eu
cd "$(dirname "$0")/.."
root=$(pwd)
export CARGO_TARGET_DIR="${CARGO_TARGET_DIR:-$root/target/m-cseam}"
cargo build --offline --release -p vc-crypto --features test-mode -j "${JOBS:-6}"
mkdir -p target/crypto
new=target/crypto/.libvulti_crypto.$$
cp "$CARGO_TARGET_DIR/release/libvulti_crypto.dylib" "$new"
install_name_tool -id "$root/target/crypto/libvulti_crypto.dylib" "$new"
codesign -f -s - "$new" 2>/dev/null
mv "$new" target/crypto/libvulti_crypto.dylib
ls -l target/crypto/libvulti_crypto.dylib
