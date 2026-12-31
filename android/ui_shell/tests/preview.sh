#!/bin/sh
# Exercise the Android file viewer with recording workers and no device.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
root=$here/../../..
ws=${1:?folder produced by android/ui_shell/workspace.sh on 0.0.25}
tmp=$(mktemp -d "${2:-${TMPDIR:-/tmp}}/phone-preview.XXXXXXXX")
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
sed '/^fn draw_file_preview(/,$d' "$root/blood/ui_app/screens/file_view.blood" > preview.blood
cp "$root/blood/ui_app/screens/photo_zoom.blood" .
sed -n '/^fn stop_pinch(/,/^}/p; /^fn preview_pinch(/,/^}/p' "$here/../entry.blood" >> preview.blood
{
    echo 'namespace app.b'
    sed -n '/^pub fn preview_encoding(/,/^}/p; /^pub fn preview_unit(/,/^}/p; /^pub fn preview_utf16(/,/^}/p; /^fn last(/p; /^fn extension(/,/^}/p; /^@derive(Copy, Eq) pub enum Peek /p; /^pub fn is_image(/,/^}/p; /^pub fn peek_of(/,/^}/p' "$root/blood/ui_app/screens/b_model.blood"
} > kind.blood
cat > jobs.blood <<'BLOOD'
namespace ui_shell.jobs
pub enum Job { Page { pdf: Vec<u8>, side: u64, page: u64 = 0 }, Pixels { image: Vec<u8>, side: u64 } }
BLOOD
cp "$here/preview_tests.blood" .
# Bare "blood test" selects every toolkit member of this workspace.
cd "$tmp"
blood test app
