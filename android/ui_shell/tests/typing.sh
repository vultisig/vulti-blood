#!/bin/sh
# typing.sh ASSEMBLED_ANDROID [scratch-parent]      what the keyboard is asked to be for each field that the app can name, with the focus there and without it.
set -eu
here=$(cd "$(dirname "$0")" && pwd); from=$(cd "${1:?assembled Android workspace}" && pwd)
export BLOOD_OFFLINE=1 BLOOD_TOOLCHAIN_AUTO=0
tmp=$(mktemp -d "${2:-${TMPDIR:-/tmp}}/typing.XXXXXXXX")
trap 'rm -rf "$tmp"' EXIT
. "$here/linux-app.sh"
cp "$here/typing_tests.blood" "$tmp/app/tests/"
cd "$tmp"
blood test app -k "Android's keyboard" --show-output < /dev/null
