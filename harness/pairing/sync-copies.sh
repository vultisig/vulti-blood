#!/bin/sh
# blood/pairing stands on other packages as COPIES in namespaces of its own
# (Blood takes no path out of a package): edit the sources, then run this.
#
#   blood/shares, all but package, seam*, tests  -> shares_*.blood  pairing.shares
#   blood/p256/{mont,params,point,scalar}.blood  -> shares_p256_*.blood, in the
#                      place of blood/shares's own copies of them (the source,
#                      so that pairing need not wait for shares to take it)
#   blood/p256/ecdsa.blood                       -> p256_ecdsa.blood, into the
#                      same namespace (pairing.shares.p256)
#   blood/pqid/pqid.blood                        -> pqid.blood      pairing.pqid
#   blood/mldsa, all but package, seam, tests    -> pqid_mldsa_*.blood  pairing.pqid.mldsa
#   blood/mlkem, all but package, seam, tests    -> mlkem_*.blood   pairing.mlkem
#
#   harness/pairing/sync-copies.sh           write the copies
#   harness/pairing/sync-copies.sh --check   say which differ, and fail
set -eu
cd "$(dirname "$0")/../.."
check=${1:-}
bad=0
copy() {
    # $1 source, $2 copy, then sed arguments
    src=$1; dst=blood/pairing/$2; shift 2
    { echo "// A COPY of $src (harness/pairing/sync-copies.sh): edit there."
      sed "$@" "$src"; } > "$dst.new"
    if [ "$check" = --check ]; then
        cmp -s "$dst.new" "$dst" || { echo "sync-copies: $dst is not a copy of $src" >&2; bad=1; }
        rm "$dst.new"
    else
        mv "$dst.new" "$dst"
    fi
}
for f in blood/shares/*.blood; do
    n=$(basename "$f")
    case $n in package.blood|seam*|shares_tests.blood|p256_*) continue;; esac
    copy "$f" "shares_$n" -e '/^ *\/\//!s/\bshares\./pairing.shares./g' -e 's/^namespace shares$/namespace pairing.shares/'
done
for f in mont params point scalar; do
    copy blood/p256/$f.blood shares_p256_$f.blood -e 's/^namespace p256$/namespace pairing.shares.p256/'
done
copy blood/p256/ecdsa.blood p256_ecdsa.blood -e 's/^namespace p256$/namespace pairing.shares.p256/'
copy blood/pqid/pqid.blood pqid.blood -e '/^ *\/\//!s/\bpqid\./pairing.pqid./g' -e 's/^namespace pqid$/namespace pairing.pqid/'
for f in params field poly mldsa; do
    copy blood/mldsa/$f.blood pqid_mldsa_$f.blood -e '/^ *\/\//!s/\bmldsa\./pairing.pqid.mldsa./g' -e 's/^namespace mldsa$/namespace pairing.pqid.mldsa/'
done
for f in params field poly kpke mlkem; do
    copy blood/mlkem/$f.blood mlkem_$f.blood -e 's/^namespace mlkem$/namespace pairing.mlkem/'
done
exit $bad
