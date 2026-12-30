#!/bin/sh
# blood/cosign uses blood/shares and blood/seal (seal.blood, rng.blood and
# xchacha.blood) as COPIES in namespaces of its own (Blood takes no path out
# of a package): edit there, then run this. seal's own copy of blood/p256 is
# the one inside blood/shares, so it is not taken twice.
#
#   harness/cosign/sync-copies.sh           write the copies
#   harness/cosign/sync-copies.sh --check   say which differ, and fail
set -eu
cd "$(dirname "$0")/../.."
check=${1:-}
pkg=cosign
bad=0
copy() {
    # $1 source, $2 copy, then sed arguments
    src=$1; dst=blood/$pkg/$2; shift 2
    { echo "// A COPY of $src (harness/$pkg/sync-copies.sh): edit there."
      sed "$@" "$src"; } > "$dst.new"
    if [ "$check" = --check ]; then
        cmp -s "$dst.new" "$dst" || { echo "sync-copies: $dst is not a copy of $src" >&2; bad=1; }
        rm "$dst.new"
    else
        mv "$dst.new" "$dst"
    fi
}
for f in blood/shares/*.blood; do
    b=$(basename "$f")
    case $b in package.blood|seam*.blood|shares_tests.blood) continue;; esac
    copy "$f" "shares_$b" -e "/^ *\/\//!s/\bshares\./$pkg.shares./g" -e "s/^namespace shares\$/namespace $pkg.shares/"
done
for f in seal rng xchacha; do
    copy blood/seal/$f.blood seal_$f.blood \
        -e '/^ *\/\//!s/\bseal\.p256\./cosign.shares.p256./g' \
        -e '/^ *\/\//!s/\bseal\.xchacha\b/cosign.seal.xchacha/g' \
        -e 's/^namespace seal$/namespace cosign.seal/'
done
exit $bad
