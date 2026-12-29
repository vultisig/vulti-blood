#!/bin/sh
# Run in a small, disposable workspace using the assembled Darwin shell.
# Only synthetic inputs and headless service layers are used.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
assembled=$(cd "${1:?assembled phone workspace}" && pwd)
d=$(mktemp -d "${2:-$PWD}/phone-sheets.XXXXXXXX")
trap 'rm -rf "$d"' EXIT
export BLOOD_OFFLINE=1 BLOOD_TOOLCHAIN_AUTO=0
mkdir -p "$d/app" "$d/shell" "$d/pkg"
cp -R "$assembled/shell/ui_shell" "$d/shell/"
cp -R "$assembled/pkg/objc" "$d/pkg/"
cp "$here/backup_tests.blood" "$d/app/"
cp "$here"/../hold*.blood "$here"/../frame_clock*.blood "$here"/../picker*.blood "$here"/../media_queue*.blood "$here"/../save_stage*.blood "$here/../../../blood/ui_app/core/looks.blood" "$d/app/"
echo 'Workspace { members: ["app", "shell/ui_shell", "pkg/objc"] }' >"$d/workspace.blood"
cat > "$d/app/package.blood" <<'PKG'
Package {
    name: "app"
    caps: [.Fs, .Scheduler]
    deps: [Dep { name: "ui_shell", allow_ffi: true }, Dep { name: "objc", allow_ffi: true }]
    ffi: Ffi { symbols: ["vulti_ios_*", "blood_ios_*"] }
}
PKG
{
    echo 'namespace app.host'
    sed -n '/^pub fn plain(/,/^}/p; /^pub fn spent(/,/^}/p' "$here/../../../blood/ui_app/core/host.blood"
} >"$d/app/host.blood"
{
    echo 'namespace app.b'
    sed -n '/^pub fn safe_name(/,/^}/p' "$here/../../../blood/ui_app/screens/b_model.blood"
} >"$d/app/safe.blood"
cd "$d"
blood test app
blood test app --release
"$here/lifecycle.sh" "$PWD"
