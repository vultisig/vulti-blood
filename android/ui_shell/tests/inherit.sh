#!/bin/sh
# inherit.sh ASSEMBLED_ANDROID [scratch-parent]      what the released app kept in its preferences, taken over once (`app.inherit`), in the app as it is assembled.
set -eu
here=$(cd "$(dirname "$0")" && pwd); from=$(cd "${1:?assembled Android workspace}" && pwd)
export BLOOD_OFFLINE=1 BLOOD_TOOLCHAIN_AUTO=0
tmp=$(mktemp -d "${2:-${TMPDIR:-/tmp}}/inherit.XXXXXXXX")
trap 'rm -rf "$tmp"' EXIT
. "$here/linux-app.sh"
cp "$here/inherit_tests.blood" "$tmp/app/tests/"
cd "$tmp"
blood test app -k "released app's preferences are taken once" < /dev/null
blood test app -k "what the released app kept and cannot be read" < /dev/null
