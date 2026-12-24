#!/bin/sh
# Copies the declarations of the reverse seam, blood/cryp/cryp.blood, into the
# packages that use them, each copy in a namespace of its package (as
# sync-sjson.sh does, and for the same reason). With each copy goes what the
# linker needs: <module>/crypto/libvulti_crypto.tbd, a text that names the
# library's symbols and stands in for the library, which must lie inside the
# package (Blood takes no path out of it) and is not in git. The library itself
# is made by crypto-seam/build.sh. Edit the source, then run this.
#
#   scripts/sync-cryp.sh           write the copies
#   scripts/sync-cryp.sh --check   say which differ, and fail
#                                  (crypto-seam/tests/copies.rs runs it)
set -eu
cd "$(dirname "$0")/.."
modules="blob share device vaults"
bad=0
put() {
    if [ "${1:-}" = --check ]; then
        cmp -s "$2.new" "$2" || { echo "sync-cryp: $2 is not a copy of the source" >&2; bad=1; }
        rm "$2.new"
    else
        mv "$2.new" "$2"
    fi
}
stub() {
    # Beside the Blood libraries: target/blood and target/crypto.
    symbols=$(sed -n '/#ifdef VC_TEST_MODE/q; s/^int64_t \(vc_[a-z0-9_]*\)(.*/_\1/p' seam/crypto.h | paste -sd, - | sed 's/,/, /g')
    cat <<EOF
--- !tapi-tbd
tbd-version:     4
targets:         [ arm64-macos ]
install-name:    '@loader_path/../crypto/libvulti_crypto.dylib'
exports:
  - targets:         [ arm64-macos ]
    symbols:         [ $symbols ]
...
EOF
}
for m in cryp $modules; do
    mkdir -p "blood/$m/crypto"
    stub > "blood/$m/crypto/libvulti_crypto.tbd.new"
    put "${1:-}" "blood/$m/crypto/libvulti_crypto.tbd"
    [ "$m" != cryp ] || continue
    sed -e "s/^namespace cryp\$/namespace $m.cryp/" \
        -e "s|^// THE SOURCE is blood/cryp/cryp.blood\. The other packages have copies in a\$|// A COPY of blood/cryp/cryp.blood. The packages have copies in a|" \
        blood/cryp/cryp.blood > "blood/$m/cryp.blood.new"
    put "${1:-}" "blood/$m/cryp.blood"
done
# The JSON reader for those of them that read JSON (as sync-sjson.sh does for
# its own list), and, for `device`, the vault entry and the host names, whose
# source is `merge`.
copy() { # source, its namespace, module, the copy's namespace
    sed -e "s/^namespace $2\$/namespace $4/" \
        -e "s|^// THE SOURCE is blood/sjson/sjson.blood\. The other packages have copies in a\$|// A COPY of blood/sjson/sjson.blood. The packages have copies in a|" \
        -e "s/merge\.sjson\./$3.sjson./g; s/merge\.entry\./$3.entry./g; s/merge\.quick\./$3.quick./g" \
        "$1" > "blood/$3/$(basename "$1").new"
    put "${check:-}" "blood/$3/$(basename "$1")"
}
check=${1:-}
for m in share device; do copy blood/sjson/sjson.blood sjson $m $m.sjson; done
for f in entry quick; do copy blood/merge/$f.blood merge.$f device device.$f; done
exit $bad
