#!/bin/bash
# Only the existing data codec and synthetic messages. No socket access.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$here/../../../.." && pwd)
dir=$(mktemp -d "${TMPDIR:-/tmp}/iroh-packet-vectors.XXXXXXXX")
printf 'Offline packet workspace %s\n' "$dir"
cp "$root"/blood/net/iroh/relay/{package,frames,held}.blood "$dir/"
cp "$here"/{packet_route,packet_route_tests}.blood "$dir/"
cd "$dir"
export BLOOD_OFFLINE=1 BLOOD_TOOLCHAIN_AUTO=0 BLOOD_JOBS=1
blood test "$@" </dev/null
