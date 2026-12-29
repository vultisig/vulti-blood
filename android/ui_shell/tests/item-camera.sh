#!/bin/sh
# Actual handset camera transitions with a recording host and synthetic bytes.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
ws=$(cd "${1:?assembled Android workspace}" && pwd)
tmp=$(mktemp -d "${2:-${TMPDIR:-/tmp}}/item-camera.XXXXXXXX")
trap 'rm -rf "$tmp"' EXIT
export BLOOD_OFFLINE=1 BLOOD_TOOLCHAIN_AUTO=0
cd "$tmp"
mkdir app
echo 'Workspace { members: ["app"] }' > workspace.blood
echo 'Package { name: "app", src: "." }' > app/package.blood
screens=$ws/app/screens
{
    sed -n '/^namespace app/,$p' "$screens/item_camera.blood"
    sed -n '/^fn eye_close(/,/^}/p; /^fn camera_came(/,/^}/p' "$screens/camera.blood"
    sed -n '/^fn phone_folder_ready(/,/^}/p' "$screens/file_actions.blood"
    sed -n '/^@derive(Copy, Eq) pub enum Scan /p' "$screens/scan.blood"
} | sed 's/needs { app.host.Host } //g; s/ui_shell.jobs.Answer/Answer/g; s/ui_shell.picture.Read/Read/g; s/app.host.wipe/wipe/g; s/app.host.Host.now/now/g' >app/item_camera.blood
grep -q 'item_camera_hidden(mut d.front.s)' "$ws/app/main.blood"
grep -q 'app.item_read(mut s, owner, move read)' "$ws/app/groups/items.blood"
grep -q 'if s.items.item_camera.is_some() { return }' "$screens/camera.blood"
cp "$here/item_camera_tests.blood" app/
blood test app
