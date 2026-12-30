#!/bin/sh
# Copies the Blood sources blood/actlog stands on into it, each in a namespace
# of its own (as scripts/sync-cryp.sh does). The sources are read-only here:
# edit there, then run this.
#   harness/actlog/sync-copies.sh           write the copies
#   harness/actlog/sync-copies.sh --check   say which differ, and fail
set -eu
cd "$(dirname "$0")/../.."
bad=0
check=${1:-}
put() {
    if [ "$check" = --check ]; then
        cmp -s "$1.new" "$1" || { echo "sync-copies: $1 is not a copy of its source" >&2; bad=1; }
        rm "$1.new"
    else
        mv "$1.new" "$1"
    fi
}
head() { printf '// A COPY of %s (harness/actlog/sync-copies.sh): edit the source.\n' "$1"; }
{ head blood/sjson/sjson.blood; sed -e 's/^namespace sjson$/namespace actlog.sjson/' blood/sjson/sjson.blood; } > blood/actlog/sjson.blood.new
put blood/actlog/sjson.blood
{ head blood/merge/entry.blood; sed -e 's/^namespace merge\.entry$/namespace actlog.entry/' -e 's/merge\.sjson\./actlog.sjson./g; s/merge\.entry\./actlog.entry./g; s/merge\.seam\.put_entry/actlog.seam/g' blood/merge/entry.blood; } > blood/actlog/entry.blood.new
put blood/actlog/entry.blood
# Rust's trim and to_lowercase (item.rs's port has them).
for f in text casing; do
    { head blood/item/$f.blood; sed -e 's/^namespace item\.text$/namespace actlog.text/' blood/item/$f.blood; } > blood/actlog/$f.blood.new
    put blood/actlog/$f.blood
done
# sites.rs: site_of_login, site_name (the Public Suffix List stays a service).
{ head blood/quick/sites.blood; sed -e 's/^namespace quick\.sites$/namespace actlog.sites/' -e 's/quick\.sites\./actlog.sites./g' blood/quick/sites.blood; } > blood/actlog/sites.blood.new
put blood/actlog/sites.blood
# P-384 points: backup.rs reads and writes public keys (SubjectPublicKeyInfo).
for f in mont params point; do
    { head blood/p384/$f.blood; sed -e 's/^namespace p384$/namespace actlog.p384/' blood/p384/$f.blood; } > blood/actlog/p384_$f.blood.new
    put blood/actlog/p384_$f.blood
done
exit $bad
