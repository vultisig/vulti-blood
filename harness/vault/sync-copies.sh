#!/bin/sh
# blood/vault stands on other Blood packages as COPIES in namespaces of its
# own (Blood takes no path out of a package). The sources are read-only here:
# edit them there, then run this.
#
#   harness/vault/sync-copies.sh           write the copies
#   harness/vault/sync-copies.sh --check   say which differ, and fail
#
# blood/shares is copied whole (reports/crypto/sharing.md, "Building on it"):
# P-384 and the JSON reader are inside it, and everything here uses those.
set -eu
cd "$(dirname "$0")/../.."
check=${1:-}
# `put` runs at the end of a pipe, in a shell of its own: what it finds goes
# through a file, not a variable.
stale=$(mktemp)
trap 'rm -f "$stale"' EXIT
d=blood/vault
put() {
    # $1 source, $2 copy; the copy's text on stdin
    { printf '// A COPY of %s (harness/vault/sync-copies.sh): edit the source.\n' "$1"; cat; } > "$2.new"
    if [ "$check" = --check ]; then
        cmp -s "$2.new" "$2" || { echo "sync-copies: $2 is not a copy of $1" >&2; echo "$2" >> "$stale"; }
        rm "$2.new"
    else
        mv "$2.new" "$2"
    fi
}
for f in blood/shares/*.blood; do
    n=$(basename "$f")
    case $n in package.blood|seam*.blood|shares_tests.blood) continue ;; esac
    sed -e '/^ *\/\//!s/\bshares\./vault.shares./g' -e 's/^namespace shares/namespace vault.shares/' "$f" | put "$f" "$d/shares_$n"
done
# ECDSA, which blood/shares does not have, on ITS P-384.
sed -e 's/^namespace p384$/namespace vault.shares.p384/' blood/p384/ecdsa.blood | put blood/p384/ecdsa.blood $d/shares_p384_ecdsa.blood
sed -e 's/^namespace merge\.entry$/namespace vault.entry/' -e 's/merge\.sjson\./vault.shares.sjson./g; s/merge\.entry\./vault.entry./g' \
    blood/merge/entry.blood | put blood/merge/entry.blood $d/entry.blood
sed -e 's/^namespace merge\.activity$/namespace vault.activity/' blood/merge/activity.blood | put blood/merge/activity.blood $d/activity.blood
# merge.blood, CHANGED as harness/sync/sync-copies.sh changes it: `combine`
# asks the copy of sites.rs, `is_app_record` is pub(crate) at this commit.
sed -e 's/^namespace merge$/namespace vault.merge/' \
    -e 's/merge\.entry\./vault.entry./g; s/merge\.activity\./vault.activity./g' \
    -e 's/^pub fn combine(logins: \[vault\.entry\.Entry\], domains: \[merge\.quick\.Domain\]) -> Option<vault\.entry\.Entry>$/pub fn combine(logins: [vault.entry.Entry]) -> Option<vault.entry.Entry> needs { vault.sites.Psl }/' \
    -e '/^    fails { merge\.quick\.UnknownDomain }$/d' \
    -e 's/merge\.quick\.clean_alt_hosts(\(.*\), alt, domains)?/vault.sites.clean_alt_hosts(\1, alt)/' \
    -e 's/^fn is_app_record(/pub fn is_app_record(/' \
    blood/merge/merge.blood | put blood/merge/merge.blood $d/merge.blood
sed -e 's/^namespace quick\.sites$/namespace vault.sites/' blood/quick/sites.blood | put blood/quick/sites.blood $d/sites.blood
for f in text casing; do
    sed -e 's/^namespace item\.text$/namespace vault.text/' blood/item/$f.blood | put blood/item/$f.blood $d/$f.blood
done
for f in error text totp; do
    sed -e 's/^namespace totp$/namespace vault.totp/; s/^namespace totp\.text$/namespace vault.totp.text/' -e '/^ *\/\//!s/\btotp\.text\./vault.totp.text./g' \
        blood/totp/$f.blood | put blood/totp/$f.blood $d/totp_$f.blood
done
sed -e 's/^namespace xchacha$/namespace vault.xchacha/' blood/xchacha/xchacha.blood | put blood/xchacha/xchacha.blood $d/xchacha.blood
for f in params field poly mldsa; do
    sed -e 's/^namespace mldsa$/namespace vault.pqid.mldsa/' blood/mldsa/$f.blood | put blood/mldsa/$f.blood $d/mldsa_$f.blood
done
sed -e 's/^namespace pqid$/namespace vault.pqid/' -e 's/pqid\.mldsa\./vault.pqid.mldsa./g' blood/pqid/pqid.blood | put blood/pqid/pqid.blood $d/pqid.blood
# seal3, on the P-384, the errors, the random bytes and the HKDF above.
sed -e 's/^namespace seal3$/namespace vault.seal3/' -e '/^ *\/\//!s/\bseal3\.shares\./vault.shares./g; /^ *\/\//!s/\bseal3\.xchacha\./vault.xchacha./g; /^ *\/\//!s/\bseal3\.mlkem\./vault.seal3.mlkem./g' \
    blood/seal3/seal3.blood | put blood/seal3/seal3.blood $d/seal3.blood
for f in params field poly kpke mlkem; do
    sed -e 's/^namespace mlkem$/namespace vault.seal3.mlkem/' blood/mlkem/$f.blood | put blood/mlkem/$f.blood $d/mlkem_$f.blood
done
# unlock for P-384, on the same.
for f in unlock_p384 stack; do
    sed -e 's/^namespace unlock\b/namespace vault.unlock/' -e '/^ *\/\//!s/\bunlock\.\(BadPartial\|cover_stack\)/vault.unlock.\1/g; /^ *\/\//!s/\bunlock\.shares\./vault.shares./g' \
        blood/unlock/$f.blood | put blood/unlock/$f.blood $d/unlock_${f#unlock_}.blood
done
# vault3, on the same P-384, seal3, ML-DSA key and HKDF.
sed -e 's/^namespace vault3$/namespace vault.vault3/' -e '/^ *\/\//!s/\bvault3\.seal3\.xchacha\./vault.xchacha./g; /^ *\/\//!s/\bvault3\.\(shares\|seal3\|pqid\)\./vault.\1./g' \
    blood/vault3/vault3.blood | put blood/vault3/vault3.blood $d/vault3.blood
if [ -s "$stale" ]; then exit 1; fi
