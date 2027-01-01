#!/bin/sh
# Exercise the assembled phone and sheet motion policy on headless Android scenes.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
ws=${1:?folder produced by android/ui_shell/workspace.sh on 0.0.25}
out=$(mktemp -d "${2:-${TMPDIR:-/tmp}}/motion.XXXXXXXX")
trap 'rm -rf "$out"' EXIT
export BLOOD_OFFLINE=1 BLOOD_TOOLCHAIN_AUTO=0
mkdir "$out/policy" "$out/pkg"
for pkg in abi color gpu motion ui verify; do cp -R "$ws/pkg/$pkg" "$out/pkg/"; done
# What only the toolkit's own tests need.
sed -i.was '/^    test_deps: \[$/,/^    \]/d' "$out/pkg/ui/android/package.blood"; rm "$out/pkg/ui/android/"*_tests.blood
cat > "$out/workspace.blood" <<'BLOOD'
Workspace {
    members: ["pkg/abi", "pkg/color", "pkg/gpu", "pkg/motion", "pkg/verify",
              "pkg/ui", "pkg/ui/android", "pkg/ui/authority", "pkg/ui/doc",
              "pkg/ui/handoff", "pkg/ui/render_plan", "pkg/ui/tokens", "policy"]
}
BLOOD
cat > "$out/policy/package.blood" <<'BLOOD'
Package {
    name: "phone_motion_tests"
    deps: [
        Dep { name: "ui", allow_ffi: true },
        Dep { name: "ui.android", allow_ffi: true },
    ]
}
BLOOD
{
    echo 'namespace phone_motion_tests'
    sed -n '/^fn phone_layout_blocks(/,/^}/p; /^fn phone_motion</,/^}/p; /^fn phone_edges(/,/^}/p' "$ws/app/main.blood"
    sed '1,/^namespace app$/d' "$ws/app/press.blood"
    sed -n '/^@derive(Copy) struct Showing /p; /^fn sheet_route</,/^}/p' "$ws/app/sheet_host.blood"
} > "$out/policy/policy.blood"
cp "$here/motion_tests.blood" "$out/policy/"
(cd "$out" && blood test policy)
