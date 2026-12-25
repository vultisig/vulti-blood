#!/bin/bash
# The signature, with zeroize added at one place at a time to SCRATCH copies of
# the crates (tools/zeroize.patch; each place behind a --cfg).
#   variants.sh <folder with the patched copies> <profile> <build folder>
set -e
here=$(cd "$(dirname "$0")/.." && pwd)
crates=$1 profile=$2 out=$3
one() {
    local name=$1; shift
    local w=$out/$name-$profile
    mkdir -p "$w/src" && cp "$here/Cargo.toml" "$here/Cargo.lock" "$w/" && cp "$here/src/main.rs" "$w/src/"
    if [[ $name == features ]]; then
        sed -i 's/^sha2 = .*/sha2 = { version = "=0.11.3", features = ["zeroize"] }/; s/^hmac = .*/hmac = { version = "=0.13.0", features = ["zeroize"] }/' "$w/Cargo.toml"
    fi
    printf '\n[patch.crates-io]\n' >> "$w/Cargo.toml"
    for c in ecdsa-0.17.0 rfc6979-0.6.0 primeorder-0.14.0; do
        echo "${c%-*} = { path = \"$crates/$c\" }" >> "$w/Cargo.toml"
    done
    (cd "$w" && RUSTFLAGS="$*" CARGO_TARGET_DIR="$w/target" cargo build -j 2 --offline --profile "$profile" 2> build.log) || { tail -30 "$w/build.log"; return 1; }
    "$w/target/$profile/nonce-residue" sign > "$here/results/variant-$name-$profile.txt"
}
A="--cfg z_kbytes" B="--cfg z_k" C="--cfg z_kinv" D="--cfg z_drbg" G="--cfg z_digits"
one none & one kbytes $A & wait
one k $B & one kinv $C & wait
one drbg $D & one features & wait
one k-kbytes $A $B & one all $A $B $C $D $G & wait
