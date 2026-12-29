#!/bin/sh
# Compile the real assembled iOS service bindings in isolation. Never run them.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
assembled=$(cd "${1:?assembled iOS workspace}" && pwd)
out=$(mktemp -d "${2:-${TMPDIR:-/tmp}}/phone-bindings.XXXXXXXX")
out=$(cd "$out" && pwd)
echo "Darwin IR and logs in $out"
export BLOOD_OFFLINE=1 BLOOD_TOOLCHAIN_AUTO=0
mkdir "$out/app" "$out/shell" "$out/pkg"
cp -R "$assembled/shell/ui_shell" "$out/shell/"
cp -R "$assembled/pkg/objc" "$out/pkg/"
cp "$assembled/app/media_queue.blood" "$assembled/app/save_stage.blood" "$assembled/app/core/looks.blood" "$out/app/"
{
    echo 'namespace app.b'
    sed -n '/^pub fn safe_name(/,/^}/p' "$assembled/app/screens/b_model.blood"
} >"$out/app/safe.blood"
cp "$here/phone_bindings.blood" "$out/app/main.blood"
{
    echo 'namespace app.host'
    sed -n '/^pub fn plain(/,/^}/p; /^pub fn spent(/,/^}/p' "$assembled/app/core/host.blood"
} > "$out/app/host.blood"
cd "$out"
echo 'Workspace { members: ["app", "shell/ui_shell", "pkg/objc"] }' >workspace.blood
cat >app/package.blood <<'PKG'
Package {
    name: "app"
    deps: [Dep { name: "objc", allow_ffi: true }, Dep { name: "ui_shell", allow_ffi: true }]
    caps: [.Scheduler, .Fs]
    ffi: Ffi { symbols: ["vulti_ios_*"] }
}
PKG
blood build app.main --target aarch64-apple-darwin --emit ir -o ir >build.log 2>&1 || { tail -40 build.log; exit 1; }
sh "$here/phone-ir.sh" ir
if [ -n "${CLANG:-}" ]; then
    mkdir objects
    for f in ir/*.ll; do
        "$CLANG" -target arm64-apple-ios17.4 -Wno-override-module -c "$f" -o "objects/$(basename "$f").o"
    done
    echo "Compiled $(ls objects | wc -l) arm64 objects"
fi
