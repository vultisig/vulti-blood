#!/bin/sh
# Fetches the Wycheproof vectors of ML-DSA-65 verification from the project's own repository
# (github.com/C2SP/wycheproof) at one pinned commit, and checks the file against SHA256SUMS
# beside this script. 1.7 MB, not committed. Needs curl, and sha256sum (Linux) or shasum (macOS).
#   vectors/wycheproof/fetch.sh [output dir]      default: target/wycheproof
set -eu
here=$(cd "$(dirname "$0")" && pwd)
out=${1:-"$here/../../target/wycheproof"}
commit=cb2308fa39a7451e03405ef4796d62dc9924d82d
base=https://raw.githubusercontent.com/C2SP/wycheproof/$commit/testvectors_v1
mkdir -p "$out"
out=$(cd "$out" && pwd)
while read -r _ file; do
    [ -s "$out/$file" ] && continue
    curl -fsS --retry 3 -o "$out/$file.part" "$base/$file"
    mv "$out/$file.part" "$out/$file"
done < "$here/SHA256SUMS"
cd "$out"
if command -v sha256sum >/dev/null 2>&1; then
    sha256sum -c "$here/SHA256SUMS"
else
    shasum -a 256 -c "$here/SHA256SUMS"
fi
