#!/bin/sh
# Exercise the Blood form and picker reply handlers using a recording host.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
root=$here/../../../blood/ui_app
d=$(mktemp -d "${1:-${TMPDIR:-/tmp}}/item-still.XXXXXXXX")
trap 'rm -rf "$d"' EXIT
export BLOOD_OFFLINE=1 BLOOD_TOOLCHAIN_AUTO=0
mkdir "$d/app"
echo 'Workspace { members: ["app"] }' >"$d/workspace.blood"
echo 'Package { name: "app", src: "." }' >"$d/app/package.blood"
{
    echo 'namespace app'
    sed -n '/^@derive(Copy, Eq) pub enum Scan /p; /^const PICTURE_MOST:/p; /^fn App.scan_wanted(/p; /^fn App.photo_only(/p; /^fn App.still_form(/,/^}/p; /^fn App.offers_still(/,/^}/p; /^fn scan_still(/,/^}/p; /^fn scan_image(/,/^}/p; /^fn picture_chosen(/,/^}/p' "$root/screens/scan.blood"
    sed -n '/^const PHOTOS_MOST:/p; /^fn wipe_photos(/p' "$root/screens/photos.blood"
} | sed 's/ui_shell.jobs.Answer/Answer/g; s/ui_shell.jobs.Job/Job/g; s/app.host.Host/Host/g; s/app.host.wipe/wipe/g' >"$d/app/picker.blood"
grep -q 'app.scan_still(mut s, what, turn)' "$root/groups/items.blood"
grep -q 'msg: .ScanStill { what, turn: s.items.scan_turn }' "$root/screens/scan.blood"
cp "$here/item_still_tests.blood" "$d/app/"
cd "$d"
blood test app
blood test app --release
