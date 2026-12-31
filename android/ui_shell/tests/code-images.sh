#!/bin/sh
# code-images.sh ASSEMBLED_ANDROID [scratch-parent]      the key's code as an app saves it, read by what Android reads chosen images with.
set -eu
here=$(cd "$(dirname "$0")" && pwd); from=$(cd "${1:?assembled Android workspace}" && pwd)
export BLOOD_OFFLINE=1 BLOOD_TOOLCHAIN_AUTO=0
tmp=$(mktemp -d "${2:-${TMPDIR:-/tmp}}/codes.XXXXXXXX")
trap 'rm -rf "$tmp"' EXIT
. "$here/linux-app.sh"
cp "$here/code_images_tests.blood" "$tmp/app/tests/"
cd "$tmp"
blood test app -k "code image that an app saved" --show-output < /dev/null
blood test app -k "picture without a code" --show-output < /dev/null
