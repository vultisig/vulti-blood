#!/bin/sh
# blood/emergency stands on blood/shares as COPIES in namespaces of its own
# (Blood takes no path out of a package), as reports/crypto/sharing.md,
# "Building on it", says: edit the sources there, then run this.
#
#   harness/emergency/sync-copies.sh           write the copies
#   harness/emergency/sync-copies.sh --check   say which differ, and fail
set -eu
cd "$(dirname "$0")/../.."
bad=0
for src in blood/shares/*.blood; do
    f=$(basename "$src" .blood)
    case "$f" in package | seam* | shares_tests) continue ;; esac
    dst=blood/emergency/shares_$f.blood
    { echo "// A COPY of $src (harness/emergency/sync-copies.sh): edit there."
      sed -e '/^ *\/\//!s/\bshares\./emergency.shares./g' -e 's/^namespace shares$/namespace emergency.shares/' "$src"; } > "$dst.new"
    if [ "${1:-}" = --check ]; then
        cmp -s "$dst.new" "$dst" || { echo "sync-copies: $dst is not a copy of $src" >&2; bad=1; }
        rm "$dst.new"
    else
        mv "$dst.new" "$dst"
    fi
done
exit $bad
