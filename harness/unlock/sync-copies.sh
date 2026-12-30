#!/bin/sh
# blood/unlock uses blood/shares as a COPY in a namespace of its own (Blood
# takes no path out of a package): edit there, then run this. It also makes
# the P-256 and Ed25519 versions of the files written for P-384.
#
#   harness/unlock/sync-copies.sh           write the copies
#   harness/unlock/sync-copies.sh --check   say which differ, and fail
set -eu
cd "$(dirname "$0")/../.."
check=${1:-}
pkg=unlock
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
for f in unlock seam_curve; do
    copy blood/$pkg/${f}_p384.blood ${f}_p256.blood -e '/^ *\/\//!s/384/256/g' -e '/^ *\/\//!s/\b49\b/33/g'
    copy blood/$pkg/${f}_p384.blood ${f}_ed.blood \
        -e '/^ *\/\//!s/shares\.p384\.Scalar/shares.ced.Scalar/g' \
        -e '/^ *\/\//!s/shares\.c384/shares.ced/g' \
        -e '/^ *\/\//!s/shares\.s384/shares.sed/g' \
        -e '/^ *\/\//!s/unlock\.u384/unlock.ued/g' \
        -e '/^ *\/\//!s/unlock\.seam384/unlock.seamed/g' \
        -e '/^ *\/\//!s/\b49\b/32/g'
done
exit $bad
