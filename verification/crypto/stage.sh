#!/bin/sh
# Stage test-only namespaces. Never modify the selected checkout.
set -eu
out=$1/crypto
src=$2
for file in mlkem/params mlkem/field mldsa/params mldsa/field p256/params p256/mont p256/point p256/scalar p384/params p384/mont p384/point p384/scalar frost/scalar xchacha/xchacha totp/totp totp/error totp/text; do
    mod=${file%/*}
    sed -e "s/^namespace $mod/namespace vpcrypto.$mod/" -e 's/totp\.text\./vpcrypto.totp.text./g'  "$src/$file.blood" > "$out/${mod}_${file##*/}.blood"
done
# is_blob_id is pure, while the surrounding package links the Rust crypto service.
{
    echo 'namespace vpcrypto.blob'
    sed -n '/^pub fn is_blob_id(/,/^}/p' "$src/blob/blob.blood"
} > "$out/blob_id.blood"
