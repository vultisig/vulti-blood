#!/bin/sh
# blood/seal uses the primitives of blood/p256 and blood/xchacha as COPIES in
# a namespace of its own (Blood takes no path out of a package): edit the
# sources there, then run this.
#
#   harness/seal/sync-copies.sh           write the copies
#   harness/seal/sync-copies.sh --check   say which differ, and fail
set -eu
cd "$(dirname "$0")/../.."
bad=0
copy() {
    # $1 source, $2 copy, $3 its namespace there, $4 its namespace here
    {
        echo "// A COPY of $1 (harness/seal/sync-copies.sh): edit there."
        sed "s/^namespace $3\$/namespace $4/" "$1"
    } > "$2.new"
    if [ "${5:-}" = --check ]; then
        cmp -s "$2.new" "$2" || { echo "sync-copies: $2 is not a copy of $1" >&2; bad=1; }
        rm "$2.new"
    else
        mv "$2.new" "$2"
    fi
}
for f in mont params point; do
    copy "blood/p256/$f.blood" "blood/seal/p256_$f.blood" p256 seal.p256 "${1:-}"
done
copy blood/xchacha/xchacha.blood blood/seal/xchacha.blood xchacha seal.xchacha "${1:-}"
exit $bad
