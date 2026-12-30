#!/bin/sh
# Run existing network regressions together, with local copies of the locked dependencies.
set -eu
here=$(cd "$(dirname "$0")/.." && pwd)
root=${VULTI_ROOT:-"$here/.."}
: "${BLOOD_SRC:?Use a local Blood clone with v0.0.23}"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
mkdir "$tmp/blood"
cp -R "$root/blood/net" "$root/blood/mlkem" "$root/blood/xchacha" "$tmp/blood/"
git -C "$BLOOD_SRC" archive f3fc22cb0beab5bef698feaf274a7d472deb61af pkg/cbor pkg/verify >"$tmp/deps.tar"
cd "$tmp"
tar -xf deps.tar
echo 'Workspace { members: ["blood/xchacha","blood/mlkem","blood/net/*","blood/net/iroh/*","pkg/cbor","pkg/verify"] }' >workspace.blood
sed -i.bak 's/, source: .Blood//g' blood/net/iroh/quic/package.blood blood/net/tcaddr/package.blood
# The three CLI-only programs use Host and have no declared entry points.
for mod in bonjour derp tcp6; do mv "blood/net/$mod/tool.blood" "$mod.tool"; done
blood --version
blood check blood/net
blood test blood/net --timeout 180
