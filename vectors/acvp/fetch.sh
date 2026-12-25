#!/bin/sh
# Fetches the NIST ACVP vectors of ML-KEM (FIPS 203) and ML-DSA (FIPS 204)
# from NIST's own repository at one pinned commit, and checks each file
# against SHA256SUMS beside this script. About 25 MB, so they are not
# committed. Needs curl, and sha256sum (Linux) or shasum (macOS).
#   vectors/acvp/fetch.sh [output dir]      default: target/acvp
# Used by the ignored tests acvp.rs of harness-mlkem and harness-mldsa.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
out=${1:-"$here/../../target/acvp"}
commit=3adf0837732eab0f801b387692b2db2166687208
base=https://raw.githubusercontent.com/usnistgov/ACVP-Server/$commit/gen-val/json-files
mkdir -p "$out"
out=$(cd "$out" && pwd)
while read -r _ file; do
    [ -s "$out/$file" ] && continue
    mkdir -p "$out/$(dirname "$file")"
    curl -fsS --retry 3 -o "$out/$file.part" "$base/$file"
    mv "$out/$file.part" "$out/$file"
done < "$here/SHA256SUMS"
cd "$out"
if command -v sha256sum >/dev/null 2>&1; then
    sha256sum -c "$here/SHA256SUMS"
else
    shasum -a 256 -c "$here/SHA256SUMS"
fi
