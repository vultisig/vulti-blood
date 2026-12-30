#!/bin/sh
set -eu
here=$(cd "$(dirname "$0")" && pwd)
. "$here/env.sh"
rev=0d07ddcf89721ce27cff19f8a346029fc0f28937
vt_core
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
if [ -n "${BLOOD_SRC:-}" ]; then
    git -C "$BLOOD_SRC" archive "$rev" pkg/verify > "$work/source.tar"
    tar -xf "$work/source.tar" -C "$work"
else
    curl -fsSL "https://codeload.github.com/anomalyco/blood/tar.gz/$rev" -o "$work/source.tar.gz"
    tar -xzf "$work/source.tar.gz" -C "$work" --strip-components 1 "blood-$rev/pkg/verify"
fi
root=${VULTI_ROOT:-"$here/.."}
root=$(cd "$root" && pwd)
echo "Checking $root at $(git -C "$root" rev-parse HEAD) including working tree"
for suite in sync crypto network state; do
    cp -R "$here/$suite" "$work/$suite"
done
sh "$here/crypto/stage.sh" "$work" "$root/blood"
python3 "$work/network/stage.py" "$root" "$work/network"
sh "$here/state/stage.sh" "$work" "$root"
cd "$work"
echo 'Workspace { members: ["pkg/verify", "sync", "crypto", "network", "state", "state_deps/*"] }' > workspace.blood
blood check sync crypto network state
for suite in sync crypto network state; do
    echo "Checking $suite"
    blood test "$suite" --timeout 180
done
# Use the unmodified source and original test fixtures in isolated packages.
# Overlay tests are separate from the extracted model workspace.
for overlay in "$here"/overlays/*; do
    mod=$(basename "$overlay")
    echo "Checking $mod in package"
    mkdir -p "$work/impl/$mod"
    cp "$root/blood/$mod/"*.blood "$work/impl/$mod/"
    cp "$overlay/"*_tests.blood "$work/impl/$mod/"
    (cd "$work/impl/$mod" && echo 'Workspace { members: ["."] }' >workspace.blood && blood check && blood test --timeout 180)
done
