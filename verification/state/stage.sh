#!/bin/sh
# Called against the disposable verification workspace.
set -eu
out=$1/state_deps
src=$2/blood
mkdir -p "$out/app"
for name in vault emergency actlog; do
    mkdir -p "$out/$name"
    cp "$src/$name/"*.blood "$out/$name/"
done
cp "$src/ui_app/core/autolock.blood" "$out/app/"
echo 'Package { name: "app", caps: [] }' > "$out/app/package.blood"
# Namespace and FFI declarations only. No external crypto symbols are called.
mkdir -p "$out/vaults"
for name in base32 cryp tables text vaults; do
    cp "$src/vaults/$name.blood" "$out/vaults/"
done
echo 'Package { name: "vaults", ffi: Ffi { symbols: ["vc_*"] } }' > "$out/vaults/package.blood"
