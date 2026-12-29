#!/bin/sh
# Headless UIKit event path with the actual Blood Surface and router.
# The input mimics cumulative samples from a two-finger UIKit gesture.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
assembled=$(cd "${1:?assembled iOS workspace}" && pwd)
d=$(mktemp -d "${2:-${TMPDIR:-/tmp}}/phone-pinch.XXXXXXXX")
trap 'rm -rf "$d"' EXIT
export BLOOD_OFFLINE=1 BLOOD_TOOLCHAIN_AUTO=0
mkdir "$d/app"
cp -R "$assembled/pkg" "$d/"
cp "$here"/../pinch*.blood "$here/pinch_router_tests.blood" "$d/app/"
echo 'Workspace { members: ["pkg/color", "pkg/gpu", "pkg/motion", "pkg/abi", "pkg/ui", "pkg/ui/app", "pkg/ui/authority", "pkg/ui/doc", "pkg/ui/handoff", "pkg/ui/render_plan", "pkg/ui/tokens", "pkg/verify", "app"] }' >"$d/workspace.blood"
echo 'Package { name: "app", caps: [], deps: [Dep { name: "ui", allow_ffi: true }, Dep { name: "ui.tokens" }] }' >"$d/app/package.blood"
cp "$here/../../../blood/ui_app/screens/photo_zoom.blood" "$d/app/"
{
    echo 'namespace app'
    sed -n '/^fn pinch_end(/,/^}/p; /^fn phone_pinch(/,/^}/p' "$here/../entry.blood"
} >"$d/app/router.blood"
cd "$d"
blood test app
blood test app --release
