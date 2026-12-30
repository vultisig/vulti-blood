#!/bin/sh
# reader-app.sh ASSEMBLED_ANDROID [scratch-parent]      what Android's reader is told of every screen of the app (a11y_tests.blood) against what a Mac's is told of it:
# the same names, for all that lies in the window and under nothing.
set -eu
here=$(cd "$(dirname "$0")" && pwd); from=$(cd "${1:?assembled Android workspace}" && pwd)
export BLOOD_OFFLINE=1 BLOOD_TOOLCHAIN_AUTO=0
tmp=$(mktemp -d "${2:-${TMPDIR:-/tmp}}/reader-app.XXXXXXXX")
trap 'rm -rf "$tmp"' EXIT
. "$here/linux-app.sh"
cp "$here/reader_app_tests.blood" "$tmp/app/tests/"
cd "$tmp"
blood test app -k "Android's reader" --show-output < /dev/null
