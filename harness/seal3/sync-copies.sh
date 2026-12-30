#!/bin/sh
# blood/seal3 stands on blood/shares (P-384, errors, random bytes),
# blood/mlkem and blood/xchacha as COPIES in namespaces of its own (Blood
# takes no path out of a package): edit the sources there, then run this.
#
#   harness/seal3/sync-copies.sh           write the copies
#   harness/seal3/sync-copies.sh --check   say which differ, and fail
set -eu
cd "$(dirname "$0")/../.."
check=${1:-}
bad=0
copy() {
    # $1 source, $2 copy, then sed arguments
    src=$1; dst=blood/seal3/$2; shift 2
    { echo "// A COPY of $src (harness/seal3/sync-copies.sh): edit there."
      sed "$@" "$src"; } > "$dst.new"
    if [ "$check" = --check ]; then
        cmp -s "$dst.new" "$dst" || { echo "sync-copies: $dst is not a copy of $src" >&2; bad=1; }
        rm "$dst.new"
    else
        mv "$dst.new" "$dst"
    fi
}
# All of blood/shares but its package, seam and tests (reports/crypto/sharing.md,
# "Building on it").
for f in blood/shares/*.blood; do
    n=$(basename "$f")
    case $n in package.blood|seam*.blood|shares_tests.blood) continue ;; esac
    copy "$f" "shares_$n" -e '/^ *\/\//b' -e 's/^namespace shares/namespace seal3.shares/;t' -e 's/\bshares\./seal3.shares./g'
done
for f in params field poly kpke mlkem; do
    copy "blood/mlkem/$f.blood" "mlkem_$f.blood" -e 's/^namespace mlkem$/namespace seal3.mlkem/'
done
copy blood/xchacha/xchacha.blood xchacha.blood -e 's/^namespace xchacha$/namespace seal3.xchacha/'
exit $bad
