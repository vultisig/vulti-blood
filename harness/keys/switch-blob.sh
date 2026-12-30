#!/bin/sh
# Shows what it takes to move a module from the Rust seam to blood/keys.
# Takes blood/blob/blob.blood as it is, reads `blob.cryp.` as `keys.` and
# changes nothing else, puts it in a package with blood/keys's sources (and
# no Rust library), checks it and runs harness/keys/switch/switch_tests.blood.
# The package is assembled under target/m-keys/pkg-blob.
set -eu
cd "$(dirname "$0")/../.."
PATH="$PATH:$HOME/.blood/bin"
export PATH BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1
echo "blood: $(command -v blood), $(blood --version)" >&2   # the caller's, else the installed one; the hash tells the fork from upstream's
root=$(pwd)
pkg=$root/target/m-keys/pkg-blob
mkdir -p "$pkg"
for f in keys rng xchacha pbkdf2 stream_tests; do cp "blood/keys/$f.blood" "$pkg/$f.blood"; done
sed -e 's/blob\.cryp\./keys./g' blood/blob/blob.blood > "$pkg/blob.blood"
cp harness/keys/switch/package.blood harness/keys/switch/switch_tests.blood "$pkg/"
echo "lines of blob.blood changed: $(diff blood/blob/blob.blood "$pkg/blob.blood" | grep -c '^>')  (all of them 'blob.cryp.' to 'keys.')"
cd "$pkg"
blood check
blood test
