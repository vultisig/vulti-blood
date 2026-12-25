#!/bin/sh
# Copies the Blood sources blood/quick stands on into it, each in a namespace
# of its own (as scripts/sync-cryp.sh does). The sources are read-only here:
# edit there, then run this.
#   harness-quick/sync-copies.sh           write the copies
#   harness-quick/sync-copies.sh --check   say which differ, and fail
set -eu
cd "$(dirname "$0")/.."
bad=0
put() {
    if [ "${check:-}" = --check ]; then
        cmp -s "$1.new" "$1" || { echo "sync-copies: $1 is not a copy of its source" >&2; bad=1; }
        rm "$1.new"
    else
        mv "$1.new" "$1"
    fi
}
check=${1:-}
head() { printf '// A COPY of %s (harness-quick/sync-copies.sh): edit the source.\n' "$1"; }
# P-256: field, points, ECDH, hash to curve. Not ecdsa.blood: nothing here signs.
for f in mont params point h2c; do
    { head blood/p256/$f.blood; sed -e 's/^namespace p256$/namespace quick.p256/' blood/p256/$f.blood; } > blood/quick/p256_$f.blood.new
    put blood/quick/p256_$f.blood
done
{ head blood/xchacha/xchacha.blood; sed -e 's/^namespace xchacha$/namespace quick.xchacha/' blood/xchacha/xchacha.blood; } > blood/quick/xchacha.blood.new
put blood/quick/xchacha.blood
{ head blood/sjson/sjson.blood; sed -e 's/^namespace sjson$/namespace quick.sjson/' blood/sjson/sjson.blood; } > blood/quick/sjson.blood.new
# One change of this package's own, the same as harness-passkey's (the source
# has the fault still: reports/crypto/quick.md): a text serde only passes over
# is not checked for UTF-8.
patch -s blood/quick/sjson.blood.new harness-quick/sjson-passed-over.patch
put blood/quick/sjson.blood
{ head blood/merge/entry.blood; sed -e 's/^namespace merge\.entry$/namespace quick.entry/' -e 's/merge\.sjson\./quick.sjson./g; s/merge\.entry\./quick.entry./g' blood/merge/entry.blood; } > blood/quick/entry.blood.new
put blood/quick/entry.blood
# item.rs's port, for `display_title` (quick.rs names a card and an item by
# it), and the text helpers it stands on (Rust's trim, split_whitespace and
# to_lowercase).
{ head blood/item/item.blood; sed -e 's/^namespace item$/namespace quick.item/' -e 's/item\.text\./quick.text./g' blood/item/item.blood; } > blood/quick/item.blood.new
put blood/quick/item.blood
for f in text casing; do
    { head blood/item/$f.blood; sed -e 's/^namespace item\.text$/namespace quick.text/' blood/item/$f.blood; } > blood/quick/$f.blood.new
    put blood/quick/$f.blood
done
exit $bad
