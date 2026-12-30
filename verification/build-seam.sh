#!/bin/sh
# Build only the test library against crypto-seam's local vulti-core revision.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
root=${VULTI_ROOT:-"$here/.."}
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
cp -R "$root/crypto-seam" "$root/harness/kit" "$root/Cargo.lock" "$work/"
cd "$work"
printf '[workspace]\nresolver = "2"\nmembers = ["crypto-seam", "crypto-seam/kit"]\n' >Cargo.toml
sh crypto-seam/build.sh
VULTI_ROOT="$root" VULTI_CRYPTO_DIR="$work/target/crypto" python3 "$here/sweep.py" cryp device vaults blob share
