#!/bin/sh
# Copies the sources of blood/mldsa (the ML-DSA experiment, read-only here)
# into this package under the namespace pqid.mldsa, as scripts/sync-cryp.sh
# does for cryp: Blood takes no path out of a package. The tests and the C
# seam of blood/mldsa are not copied. Edit blood/mldsa, then run this.
#
#   blood/pqid/sync-mldsa.sh           write the copies
#   blood/pqid/sync-mldsa.sh --check   say which differ, and fail
set -eu
cd "$(dirname "$0")"
src=../mldsa
bad=0
for f in params field poly mldsa; do
    grep -q '^namespace mldsa$' "$src/$f.blood" || { echo "sync-mldsa: $src/$f.blood has no 'namespace mldsa'" >&2; exit 1; }
    {
        echo "// A COPY of blood/mldsa/$f.blood, made by blood/pqid/sync-mldsa.sh: do not edit."
        sed -e 's/^namespace mldsa$/namespace pqid.mldsa/' "$src/$f.blood"
    } > "mldsa_$f.blood.new"
    if [ "${1:-}" = --check ]; then
        cmp -s "mldsa_$f.blood.new" "mldsa_$f.blood" || { echo "sync-mldsa: mldsa_$f.blood is not a copy of the source" >&2; bad=1; }
        rm "mldsa_$f.blood.new"
    else
        mv "mldsa_$f.blood.new" "mldsa_$f.blood"
    fi
done
exit $bad
