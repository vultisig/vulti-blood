#!/bin/sh
# slot-storage.sh ASSEMBLED_ANDROID [scratch-parent]      the slots on a fresh folder, in the app as it is assembled: this app's own, and the released app's.
set -eu
here=$(cd "$(dirname "$0")" && pwd); from=$(cd "${1:?assembled Android workspace}" && pwd)
export BLOOD_OFFLINE=1 BLOOD_TOOLCHAIN_AUTO=0
tmp=$(mktemp -d "${2:-${TMPDIR:-/tmp}}/slot-storage.XXXXXXXX")
trap 'rm -rf "$tmp"' EXIT
. "$here/linux-app.sh"
cp "$here/disk_tests.blood" "$tmp/app/tests/"
cd "$tmp"
blood test app -k "Android's slots" < /dev/null
