#!/bin/sh
# blood/keys/xchacha.blood is a copy of blood/xchacha/xchacha.blood (which
# this experiment may not edit), in a namespace of this package, as
# scripts/sync-cryp.sh copies cryp. One change besides the namespace: the key
# comes as a slice of 32 bytes, not as an array, so that a key held on the
# heap is read where it lies and never copied to the stack.
#
#   harness/keys/sync-xchacha.sh           write the copy
#   harness/keys/sync-xchacha.sh --check   fail if it differs
set -eu
cd "$(dirname "$0")/../.."
src=blood/xchacha/xchacha.blood
dst=blood/keys/xchacha.blood
sed -e 's/^namespace xchacha$/namespace keys.xchacha/' \
    -e '1s|^// EXPERIMENT, not shipped (reports/crypto/xchacha.md)\.$|// A COPY of blood/xchacha/xchacha.blood (harness/keys/sync-xchacha.sh): edit there.|' \
    -e 's/^pub fn hchacha20(key: \[u8; 32\], \(.*\)) {$/pub fn hchacha20(key: [u8], \1) requires key.len == 32 {/' \
    -e 's/^fn split(key: \[u8; 32\], \(.*\) requires nonce.len == 24 {$/fn split(key: [u8], \1 requires nonce.len == 24 \&\& key.len == 32 {/' \
    -e 's/^pub fn seal(key: \[u8; 32\], \(.*\) fails { Error } {$/pub fn seal(key: [u8], \1 fails { Error } requires key.len == 32 {/' \
    -e 's/^pub fn open(key: \[u8; 32\], \(.*\) fails { Error } {$/pub fn open(key: [u8], \1 fails { Error } requires key.len == 32 {/' \
    "$src" > "$dst.new"
# Each of the four signatures must have been rewritten.
[ "$(grep -c 'key: \[u8\], ' "$dst.new")" = 4 ] || { echo "sync-xchacha: the source's signatures changed" >&2; rm "$dst.new"; exit 1; }
if [ "${1:-}" = --check ]; then
    cmp -s "$dst.new" "$dst" || { echo "sync-xchacha: $dst is not a copy of $src" >&2; rm "$dst.new"; exit 1; }
    rm "$dst.new"
else
    mv "$dst.new" "$dst"
fi
