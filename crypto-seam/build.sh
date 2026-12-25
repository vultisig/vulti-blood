#!/bin/sh
# Builds the Rust side of the reverse seam as the C library the Blood
# packages here link (their package.blood names target/crypto):
#   target/crypto/libvulti_crypto.dylib    with the test mode (harnesses,
#                                          `blood test`; never ships)
# Off macOS it is libvulti_crypto.so. There each of those packages also gets a
# copy in <package>/crypto (not in git), where macOS has a .tbd: ld has no text
# that names a library's symbols, and Blood follows no link out of a package.
# The copy is for the linker alone: it carries the first one's name.
# A Blood library records the path it is found at, so harness and library
# share one copy of it, and with it one handle table.
set -eu
cd "$(dirname "$0")/.."
root=$(pwd)
export CARGO_TARGET_DIR="${CARGO_TARGET_DIR:-$root/target/m-cseam}"
mkdir -p target/crypto
if [ "$(uname -s)" != Darwin ]; then
    so=$root/target/crypto/libvulti_crypto.so
    # Its name is its path, as -id makes it below.
    cargo rustc --offline --release -p vc-crypto --features test-mode -j "${JOBS:-6}" --lib --crate-type cdylib -- -C link-arg=-Wl,-soname,"$so"
    cp "$CARGO_TARGET_DIR/release/libvulti_crypto.so" "$so.$$"
    mv "$so.$$" "$so"
    for tbd in blood/*/crypto/libvulti_crypto.tbd; do cp --remove-destination "$so" "${tbd%.tbd}.so"; done
    ls -l "$so"
    exit 0
fi
cargo build --offline --release -p vc-crypto --features test-mode -j "${JOBS:-6}"
new=target/crypto/.libvulti_crypto.$$
cp "$CARGO_TARGET_DIR/release/libvulti_crypto.dylib" "$new"
install_name_tool -id "$root/target/crypto/libvulti_crypto.dylib" "$new"
codesign -f -s - "$new" 2>/dev/null
mv "$new" target/crypto/libvulti_crypto.dylib
ls -l target/crypto/libvulti_crypto.dylib
