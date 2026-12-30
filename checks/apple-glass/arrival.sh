#!/bin/sh
# Use the assembled Apple toolkit and the app's production entry style.
# Exercise the same stacking and scrolling containers with synthetic content.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
ui=$here/../../blood/ui_app/screens
ws=${1:?path to an assembled macOS or iOS workspace}
export BLOOD_OFFLINE=1 BLOOD_TOOLCHAIN_AUTO=0 BLOOD_NO_VERDICT_CACHE=1
out=$(mktemp -d "${2:-${TMPDIR:-/tmp}}/apple-arrival.XXXXXXXX")
trap 'rm -rf "$out"' EXIT
grep -Fq 'v.col("list", ui.Box { style: arrival(mut v, !native)' "$ui/list.blood"
grep -Fq 'v.stack("find", ui.Box { style: search_motion(mut v, native)' "$ui/list.blood"
grep -Fq 'v.stack("mid", ui.Box { style: arrival(mut v, native)' "$ui/list.blood"
grep -Fq 'v.col("over", ui.Box { style: arrival(mut v, !c.page_glass)' "$ui/entry.blood"
grep -Fq 'v.scroll(s.page_key(), ui.Box { style: arrival(mut v, c.page_glass)' "$ui/entry.blood"
cp -R "$ws/pkg" "$out/pkg"
mkdir "$out/app"
cp "$here/arrival_tests.blood" "$out/app/"
echo 'Workspace { members: ["pkg/color", "pkg/gpu", "pkg/motion", "pkg/abi", "pkg/verify", "pkg/image", "pkg/ui", "pkg/ui/app", "pkg/ui/authority", "pkg/ui/doc", "pkg/ui/handoff", "pkg/ui/render_plan", "pkg/ui/tokens", "pkg/objc", "pkg/cbor", "app"] }' >"$out/workspace.blood"
echo 'Package { name: "app", deps: [Dep { name: "ui", allow_ffi: true }, Dep { name: "ui.tokens" }] }' >"$out/app/package.blood"
{
    echo 'namespace app'
    echo 'enum Msg { Up }'
    sed -n '/^fn arrival(/,/^}/p; /^fn search_motion(/,/^}/p' "$ui/motion.blood"
} >"$out/app/arrival.blood"
cd "$out"
blood test app
