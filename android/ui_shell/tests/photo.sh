#!/bin/sh
# Run only the assembled Android camera state machine, recording job requests.
# No Android device, Java runtime, storage, images or OS permissions needed.
set -eu
here=$(cd "$(dirname "$0")/.." && pwd)
ws=$(cd "${1:?assembled Android workspace}" && pwd)
d=$(mktemp -d "${2:-${TMPDIR:-/tmp}}/phone-photo.XXXXXXXX")
trap 'rm -rf "$d"' EXIT
export BLOOD_OFFLINE=1 BLOOD_TOOLCHAIN_AUTO=0
cd "$d"
echo 'Package { name: "app", src: ".", caps: [] }' >package.blood
{
    echo 'namespace app'
    echo 'enum Job { Camera'
    sed -n '/^    Photos { most:/p' "$ws/shell/ui_shell/jobs.blood"
    echo '}'
    sed -n '/^fn big(/p' "$here/phone.blood"
    echo 'fn started(move job: Job) -> u64 { match move job { .Camera => 17'
    sed -n '/^        \.Photos { most, camera, shutter } => {/,/^        }/p' "$here/phone.blood"
    echo '} }'
    sed -n '/^fn eye_open(/,/^}/p; /^fn eye_close(/,/^}/p; /^fn camera_came(/,/^}/p' "$ws/app/screens/camera.blood"
    sed -n '/^fn take_photo(/,/^}/p' "$ws/app/screens/desktop.blood"
    sed -n '/^fn preview_button_size(/,/^}/p' "$here/preview.blood"
    sed -n '/^fn phone_folder_ready(/,/^}/p' "$ws/app/screens/folders.blood"
    sed -n '/^fn phone_sheet_pair(/q; /^fn phone_photo(/,$p' "$here/photo.blood"
} | sed 's/needs { app.host.Host } //g; s/ fails { app.call.Fault }//g; s/next_photo(mut s)?/next_photo(mut s)/g; s/ui_shell.jobs.Answer/Answer/g; s/app.host.wipe/wipe/g; s/app.host.Host.now/now/g' >photo.blood
grep -q 's.handset && s.items.eye.to == .Shot { return }' "$ws/app/screens/camera.blood"
grep -q 'let on = if s.handset { phone_shutter_ticket(s) != 0 }' "$ws/app/screens/desktop.blood"
grep -q 'app.phone_shutter(mut s)' "$ws/app/groups/items.blood"
grep -q 'app.phone_picture(mut s, turn, ticket, move a)' "$ws/app/groups/items.blood"
grep -q 'on: imports.*Take Photo' "$ws/app/screens/menus.blood"
cp "$here/tests/photo_tests.blood" .
blood test app
