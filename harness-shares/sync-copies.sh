#!/bin/sh
# blood/shares uses the primitives of blood/p256, blood/p384 and blood/frost
# and the JSON reader of blood/sjson as COPIES in namespaces of its own (Blood
# takes no path out of a package): edit the sources there, then run this. It
# also makes the P-256 and Ed25519 versions of the files written for P-384
# (Blood has no array sizes as parameters).
#
#   harness-shares/sync-copies.sh           write the copies
#   harness-shares/sync-copies.sh --check   say which differ, and fail
set -eu
cd "$(dirname "$0")/.."
check=${1:-}
bad=0
copy() {
    # $1 source, $2 copy, then sed arguments
    src=$1; dst=blood/shares/$2; shift 2
    { echo "// A COPY of $src (harness-shares/sync-copies.sh): edit there."
      sed "$@" "$src"; } > "$dst.new"
    # The JSON reader's source refuses a text serde only passes over when it
    # is no UTF-8; the patch is the passkey port's (reports/crypto/passkey.md).
    if [ "$dst" = blood/shares/sjson.blood ]; then patch -s "$dst.new" harness-passkey/sjson-passed-over.patch; fi
    if [ "$check" = --check ]; then
        cmp -s "$dst.new" "$dst" || { echo "sync-copies: $dst is not a copy of $src" >&2; bad=1; }
        rm "$dst.new"
    else
        mv "$dst.new" "$dst"
    fi
}
for c in p256 p384; do
    for f in mont params point scalar; do
        copy blood/$c/$f.blood ${c}_$f.blood -e "s/^namespace $c\$/namespace shares.$c/"
    done
done
for f in field scalar edwards; do
    copy blood/frost/$f.blood frost_$f.blood -e '/^ *\/\//!s/\bfrost\./shares.frost./g'
done
copy blood/sjson/sjson.blood sjson.blood -e 's/^namespace sjson$/namespace shares.sjson/'

# P-384 to P-256. The numbers are bytes of a scalar (48: 32), of a point (49:
# 33, 97: 65), of its hex and DER.
copy blood/shares/group_p384.blood group_p256.blood \
    -e 's/^pub const SCALAR: u64 = 48$/pub const SCALAR: u64 = 32/' \
    -e 's/^pub const POINT: u64 = 49$/pub const POINT: u64 = 33/' \
    -e 's/^pub const SCALAR_JSON: u64 = 98$/pub const SCALAR_JSON: u64 = 66/' \
    -e 's/^pub const POINT_JSON: u64 = 242$/pub const POINT_JSON: u64 = 184/' \
    -e 's/^const SPKI: .*$/const SPKI: [u8; 26] = [0x30, 0x59, 0x30, 0x13, 0x06, 0x07, 0x2a, 0x86, 0x48, 0xce, 0x3d, 0x02, 0x01, 0x06, 0x08, 0x2a, 0x86, 0x48, 0xce, 0x3d, 0x03, 0x01, 0x07, 0x03, 0x42, 0x00]/' \
    -e 's/384/256/g' -e 's/\b48\b/32/g' -e 's/\b97\b/65/g' -e 's/\b120\b/91/g'
for f in lagrange sharing seam_curve; do
    copy blood/shares/${f}_p384.blood ${f}_p256.blood -e '/^ *\/\//!s/384/256/g' -e 's/\b49\b/33/g' -e 's/\b48\b/32/g'
    copy blood/shares/${f}_p384.blood ${f}_ed.blood \
        -e '/^ *\/\//!s/shares\.p384\.Scalar/shares.ced.Scalar/g' \
        -e '/^ *\/\//!s/shares\.p384\.Point/shares.frost.edwards.Point/g' \
        -e '/^ *\/\//!s/shares\.c384/shares.ced/g' \
        -e '/^ *\/\//!s/shares\.s384/shares.sed/g' -e 's/\b49\b/32/g' -e 's/\b48\b/32/g' \
        -e '/^ *\/\//!s/shares\.seam384/shares.seamed/g'
done
exit $bad
