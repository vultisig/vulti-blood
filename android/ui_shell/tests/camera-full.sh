#!/bin/sh
# camera-full.sh ASSEMBLED_ANDROID [scratch-parent]      The camera over the whole screen, drawn by the toolkit at every door to it.
set -eu
here=$(cd "$(dirname "$0")" && pwd); from=$(cd "${1:?assembled Android workspace}" && pwd)
export BLOOD_OFFLINE=1 BLOOD_TOOLCHAIN_AUTO=0
tmp=$(mktemp -d "${2:-${TMPDIR:-/tmp}}/camera.XXXXXXXX")
trap 'rm -rf "$tmp"' EXIT
. "$here/linux-app.sh"
cp "$here/camera_full_tests.blood" "$here/camera_free_tests.blood" "$tmp/app/tests/"
cd "$tmp"
blood test app -k "the camera's picture fills" --show-output < /dev/null
blood test app -k "what lies over the picture" --show-output < /dev/null
blood test app -k "without a camera, and under" --show-output < /dev/null
blood test app -k "the places go to Android" --show-output < /dev/null
