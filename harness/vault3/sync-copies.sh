#!/bin/sh
# blood/vault3 stands on blood/shares, blood/seal3 (with its ML-KEM and HKDF)
# and blood/pqid (with its ML-DSA) as COPIES in namespaces of its own (Blood
# takes no path out of a package): edit the sources there, then run this.
#
#   harness/vault3/sync-copies.sh           write the copies
#   harness/vault3/sync-copies.sh --check   say which differ, and fail
set -eu
cd "$(dirname "$0")/../.."
check=${1:-}
bad=0
copy() {
    # $1 source, $2 copy, then sed arguments
    src=$1; dst=blood/vault3/$2; shift 2
    { echo "// A COPY of $src (harness/vault3/sync-copies.sh): edit there."
      sed "$@" "$src"; } > "$dst.new"
    if [ "$check" = --check ]; then
        cmp -s "$dst.new" "$dst" || { echo "sync-copies: $dst is not a copy of $src" >&2; bad=1; }
        rm "$dst.new"
    else
        mv "$dst.new" "$dst"
    fi
}
# All of blood/shares but its package, seam and tests (reports/crypto/sharing.md,
# "Building on it"). seal3 uses this one copy too: one type for a point.
for f in blood/shares/*.blood; do
    n=$(basename "$f")
    case $n in package.blood|seam*.blood|shares_tests.blood) continue ;; esac
    copy "$f" "shares_$n" -e '/^ *\/\//b' -e 's/^namespace shares/namespace vault3.shares/;t' -e 's/\bshares\./vault3.shares./g'
done
copy blood/seal3/seal3.blood seal3.blood -e '/^ *\/\//b' -e 's/^namespace seal3$/namespace vault3.seal3/;t' \
    -e 's/\bseal3\.shares\./vault3.shares./g' -e 's/\bseal3\.\(mlkem\|xchacha\)\./vault3.seal3.\1./g'
for f in params field poly kpke mlkem; do
    copy "blood/mlkem/$f.blood" "mlkem_$f.blood" -e 's/^namespace mlkem$/namespace vault3.seal3.mlkem/'
done
copy blood/xchacha/xchacha.blood xchacha.blood -e 's/^namespace xchacha$/namespace vault3.seal3.xchacha/'
copy blood/pqid/pqid.blood pqid.blood -e '/^ *\/\//b' -e 's/^namespace pqid$/namespace vault3.pqid/;t' -e 's/\bpqid\.mldsa\./vault3.pqid.mldsa./g'
for f in params field poly mldsa; do
    copy "blood/mldsa/$f.blood" "mldsa_$f.blood" -e 's/^namespace mldsa$/namespace vault3.pqid.mldsa/'
done
exit $bad
