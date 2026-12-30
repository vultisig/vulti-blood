#!/bin/sh
# What a screen reader is told of a phone's screen (reader.blood), over the toolkit's own surface: names and roles, never what a secret field holds.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
ws=${1:?folder produced by android/ui_shell/workspace.sh}
tmp=$(mktemp -d "${2:-${TMPDIR:-/tmp}}/reader.XXXXXXXX")
trap 'rm -rf "$tmp"' EXIT
export BLOOD_OFFLINE=1 BLOOD_TOOLCHAIN_AUTO=0
mkdir "$tmp/app" "$tmp/pkg"
for pkg in abi color gpu motion ui verify; do cp -R "$ws/pkg/$pkg" "$tmp/pkg/"; done
# What only the toolkit's own tests need.
sed -i.was '/^    test_deps: \[$/,/^    \]/d' "$tmp/pkg/ui/android/package.blood"; rm "$tmp/pkg/ui/android/"*_tests.blood
cat > "$tmp/workspace.blood" <<'BLOOD'
Workspace {
    members: ["pkg/abi", "pkg/color", "pkg/gpu", "pkg/motion", "pkg/verify",
              "pkg/ui", "pkg/ui/android", "pkg/ui/authority", "pkg/ui/doc", "pkg/ui/handoff",
              "pkg/ui/render_plan", "pkg/ui/tokens", "app"]
}
BLOOD
cd "$tmp/app"
echo 'Package { name: "app", src: ".", deps: [Dep { name: "ui", allow_ffi: true }, Dep { name: "ui.android" }] }' > package.blood
cp "$ws/app/reader.blood" "$here/reader_tests.blood" .
cd "$tmp"
blood test app
