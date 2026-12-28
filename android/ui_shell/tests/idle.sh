#!/bin/sh
# Exercise the shell against the selected Android event ABI without JNI.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
root=$here/../../..
. "$here/../toolkit.sh"
export BLOOD_OFFLINE=1 BLOOD_TOOLCHAIN_AUTO=0
tmp=$(mktemp -d "${1:-${TMPDIR:-/tmp}}/idle.XXXXXXXX")
trap 'rm -rf "$tmp"' EXIT
ui=$BLOOD_SRC/pkg/ui
if [ -z "${UI_TREE:-}" ]; then
    git -C "$BLOOD_SRC" archive "$UI_REV" pkg/ui/window/core.blood pkg/ui/gpu/abi.blood \
        pkg/ui/android/view.blood pkg/ui/android/editor.blood pkg/ui/android/access.blood | tar -xf - -C "$tmp"
    ui=$tmp/pkg/ui
fi
cd "$tmp"
mkdir app ui
echo 'Workspace { members: ["app", "ui"] }' > workspace.blood
echo 'Package { name: "app", src: ".", deps: [Dep { name: "ui" }] }' > app/package.blood
echo 'Package { name: "ui", src: "." }' > ui/package.blood
{
    echo 'namespace ui.engine'
    sed -n '/^pub const EV_.*: u32 = [0-9]/p; /^pub const WHEEL_.*: u32 = [0-9]/p' "$ui/window/core.blood"
    echo '@derive(Copy)'
    sed -n '/^pub struct HostEvent {/,/^}/p' "$ui/gpu/abi.blood"
} > ui/engine.blood
{
    echo 'namespace ui.android'
    sed -n '/^pub const EV_.*: u32 = [0-9]/p' "$ui/android/view.blood" "$ui/android/editor.blood" "$ui/android/access.blood"
} > ui/android.blood
{
    echo 'namespace app'
    sed -n '/^@derive(Copy, Eq) enum Presence /p; /^fn person_input(/,/^}/p' "$here/../entry.blood"
} > app/idle.blood
cp "$root/blood/ui_app/core/autolock.blood" "$here/idle_tests.blood" app/
blood test app
