#!/bin/sh
# Standalone check of the fixture mapping and inert decision handler.
# The test package includes the geometry adapter and omits JNI and Vulkan.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
out=${1:?empty scratch directory}
export BLOOD_OFFLINE=1 BLOOD_TOOLCHAIN_AUTO=0
sh "$here/../workspace.sh" "$out"
mkdir "$out/fixtures"
sed -i 's/"view", "preview"/"view", "fixtures"/' "$out/workspace.blood"
sed '/^    ffi: Ffi/,$d' "$here/../package.blood" > "$out/fixtures/package.blood"
echo '}' >> "$out/fixtures/package.blood"
sed -n '/^namespace watch_preview/p; /^fn discard(/,/^}/p' "$here/../entry.blood" > "$out/fixtures/entry.blood"
cp "$here/../presentation.blood" "$here/../back.blood" "$here/../geometry.blood" "$here/fixture_tests.blood" "$out/fixtures/"
(cd "$out" && blood test fixtures)
