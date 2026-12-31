#!/bin/sh
# paste-offer.sh ASSEMBLED_ANDROID [scratch-parent]      Paste over a held field, drawn by the toolkit.
set -eu
here=$(cd "$(dirname "$0")" && pwd); from=$(cd "${1:?assembled Android workspace}" && pwd)
export BLOOD_OFFLINE=1 BLOOD_TOOLCHAIN_AUTO=0
tmp=$(mktemp -d "${2:-${TMPDIR:-/tmp}}/offer.XXXXXXXX")
trap 'rm -rf "$tmp"' EXIT
. "$here/linux-app.sh"
cp "$here/paste_offer_tests.blood" "$tmp/app/tests/"
cd "$tmp"
blood test app -k "Paste stands over" --show-output < /dev/null
blood test app -k "what was on the clipboard" --show-output < /dev/null
