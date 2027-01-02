#!/bin/sh
# keystore.sh ASSEMBLED_ANDROID [scratch-parent]      when the person is asked for the keystore.
set -eu
here=$(cd "$(dirname "$0")" && pwd); from=$(cd "${1:?assembled Android workspace}" && pwd)
export BLOOD_OFFLINE=1 BLOOD_TOOLCHAIN_AUTO=0
tmp=$(mktemp -d "${2:-${TMPDIR:-/tmp}}/keystore.XXXXXXXX")
trap 'rm -rf "$tmp"' EXIT
. "$here/linux-app.sh"
cp "$here/keystore_tests.blood" "$tmp/app/tests/"
cd "$tmp"
blood test app -k "a refresh of many sites" --show-output < /dev/null
blood test app -k "got its lock while the app ran" --show-output < /dev/null
blood test app -k "a yes with the face or the finger is known as one" --show-output < /dev/null
