#!/bin/sh
# disk.sh ASSEMBLED_ANDROID [scratch-parent]      the phone's own disk layer (`app.phone.Lent`), in the app as it is assembled, over a folder of its own.
set -eu
here=$(cd "$(dirname "$0")" && pwd); from=$(cd "${1:?assembled Android workspace}" && pwd)
export BLOOD_OFFLINE=1 BLOOD_TOOLCHAIN_AUTO=0
tmp=$(mktemp -d "${2:-${TMPDIR:-/tmp}}/disk.XXXXXXXX")
trap 'rm -rf "$tmp"' EXIT
. "$here/linux-app.sh"
cp "$here/disk_tests.blood" "$tmp/app/tests/"
cd "$tmp"
blood test app -k "Android's disk" < /dev/null
