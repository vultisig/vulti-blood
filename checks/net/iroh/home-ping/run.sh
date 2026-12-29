#!/bin/bash
# Patched 0.0.25. HTTP requests go to this fixture's own IPv4 loopback
# socket only. No certificates, external services or peer identities.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
work=$(mktemp -d "${TMPDIR:-/tmp}/home-ping.XXXXXXXX")
printf 'Loopback home probe workspace %s\n' "$work"
mkdir "$work/relay" "$work/ping"
cp "$here"/../../../../blood/net/iroh/relay/*.blood "$work/relay/"
cp "$here"/*.blood "$work/ping/"
cd "$work"
printf 'Workspace { members: ["relay", "ping"] }\n' >workspace.blood
export BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1 BLOOD_JOBS=1
blood --version
for mode in dev release; do
    flags=()
    if [[ $mode = release ]]; then flags=(--release); fi
    blood test relay -k 'relay ping:' -k 'home report:' "${flags[@]}" </dev/null 2>&1 | tee "tests-$mode.log"
    grep -q 'picked=8 executed=8 passed=8 failed=0 skipped=0 refused=0' "tests-$mode.log"
    blood build home_ping.main "--$mode" -o "./probe-$mode" </dev/null
    python3 "$here/loopback.py" "./probe-$mode"
done
