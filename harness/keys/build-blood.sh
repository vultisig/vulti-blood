#!/bin/sh
# Builds blood/keys (release) twice:
#
#   target/m-keys/blood/libvk_keys.a            the package as it is: random
#                                               bytes are the system's
#   target/m-keys/blood/dylib/libvk_keys.dylib  the same as a cdylib, for its size
#   target/m-keys/blood-test/libvk_keys_test.a  TEST MODE: the same sources
#                                               and, with them, the stream of
#                                               a seed (stream_tests.blood) and
#                                               the vkt_* exports
#
# The test-mode package is assembled under target/, so no source of it lies
# in blood/keys where a build could pick it up. Blood must be installed
# already (../../BLOOD_VERSION).
set -eu
cd "$(dirname "$0")/../.."
PATH="$PATH:$HOME/.blood/bin"
export PATH BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1
echo "blood: $(command -v blood), $(blood --version)" >&2   # the caller's, else the installed one; the hash tells the fork from upstream's
# The build hash differs per platform; version and store vintage must match.
want=$(sed 's/(#[0-9a-f]*, /(/' BLOOD_VERSION)
have=$(blood --version | sed 's/(#[0-9a-f]*, /(/')
[ "$want" = "$have" ] || case "$have" in
    "blood ${VB_BLOOD:-none} "*) ;;
    *) echo "this is '$have', pinned is '$want': VB_BLOOD=<version> to build with it" >&2; exit 1 ;;
esac
harness/keys/sync-xchacha.sh --check
root=$(pwd)
out=$root/target/m-keys/blood
mkdir -p "$out/dylib" "$root/target/m-keys/blood-test"
cd blood/keys
blood build keys --release --emit staticlib --emit-header "$out/vk.h" -o "$out/libvk_keys.a"
# In a folder of its own: beside the .a the linker would take it instead.
blood build keys --release --emit cdylib -o "$out/dylib/libvk_keys.dylib"
cd "$root"
pkg=$root/target/m-keys/pkg-testmode
mkdir -p "$pkg"
for f in keys rng xchacha pbkdf2 seam; do cp "blood/keys/$f.blood" "$pkg/$f.blood"; done
cp blood/keys/stream_tests.blood "$pkg/stream.blood"
cp harness/keys/testmode/testseam.blood harness/keys/testmode/package.blood "$pkg/"
cd "$pkg"
blood build keys --release --emit staticlib --emit-header "$root/target/m-keys/blood-test/vkt.h" -o "$root/target/m-keys/blood-test/libvk_keys_test.a"
ls -l "$out" "$out/dylib" "$root/target/m-keys/blood-test"
