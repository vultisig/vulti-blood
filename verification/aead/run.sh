#!/bin/sh
# Blood XChaCha20-Poly1305 conformance against cached Wycheproof fixtures.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
root=${VULTI_ROOT:-"$here/../.."}
root=$(cd "$root" && pwd)
case "$(blood --version)" in
  "blood 0.0.22 (#609f4152,"*|"blood 0.0.22 (#22a8a91f,"*) ;;
  *) echo 'Use the Vulti Blood 0.0.22 #609f4152 or #22a8a91f pin' >&2; exit 1 ;;
esac
blood --version
echo "Vulti $(git -C "$root" rev-parse HEAD) plus working tree"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
rev=0d07ddcf89721ce27cff19f8a346029fc0f28937
if [ -n "${BLOOD_SRC:-}" ]; then
    git -C "$BLOOD_SRC" archive "$rev" pkg/verify > "$work/source.tar"
    tar -xf "$work/source.tar" -C "$work"
else
    curl -fsSL --retry 3 "https://codeload.github.com/anomalyco/blood/tar.gz/$rev" -o "$work/source.tar.gz"
    tar -xzf "$work/source.tar.gz" -C "$work" --strip-components 1 "blood-$rev/pkg/verify"
fi
mkdir "$work/kat" "$work/xchacha"
cp "$root/blood/xchacha/"*.blood "$work/xchacha/"
cp "$here/"*.blood "$work/kat/"
python3 "$here/vectors.py" "$work/kat/fixture_tests.blood"
cd "$work"
echo 'Workspace { members: ["pkg/verify", "kat", "xchacha"] }' >workspace.blood
blood check kat
blood test kat --timeout 180 >run.log 2>&1 || { cat run.log; exit 1; }
cat run.log
grep -q 'passed=2 failed=0 skipped=0 refused=0' run.log
