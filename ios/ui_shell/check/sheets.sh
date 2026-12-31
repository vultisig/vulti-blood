#!/bin/sh
# sheets.sh WORKSPACE [FOLDER]      on a Mac: the tests of the phone's pickers, media jobs, staged files, row holds and frame clock, with made up inputs and layers without a window,
# in a copy of the whole workspace that ios/ui_shell/workspace.sh made. A small one of its own went stale each time these files called one more piece of the app.
# On another system its tests are refused at the first call of Apple's (`types.sh` checks the types there, those of the exported functions too).
set -eu
here=$(cd "$(dirname "$0")" && pwd)
assembled=$(cd "${1:?assembled phone workspace}" && pwd)
d=$(mktemp -d "${2:-$PWD}/phone-sheets.XXXXXXXX")
trap 'rm -rf "$d"' EXIT
export BLOOD_OFFLINE=1 BLOOD_TOOLCHAIN_AUTO=0
tar -cf - -C "$assembled" --exclude .blood . | tar -xf - -C "$d"
cp "$here/backup_tests.blood" "$d/app/"
cd "$d"
for how in --dev --release; do
    # By their names: the namespace `app` has every other test of the phone too.
    set --
    for f in hold frame_clock; do
        while IFS= read -r name; do set -- "$@" -k "$name"; done <<N
$(sed -n 's/^test "\(.*\)" {.*/\1/p' "$here/../${f}_tests.blood")
N
    done
    blood test app "$how" "$@"
    blood test app.phone_media app.save_stage "$how"
done
