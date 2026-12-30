#!/bin/sh
set -eu
here=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$1" && pwd)
b=${BLOOD_NET:-"$HOME/Dev/Vulti/blood-out/upstream-0.0.23/blood"}
out=$(mktemp -d)
trap 'rm -rf "$out"' EXIT
cd "$out"
mkdir bquic
echo 'Workspace { members: ["bquic"] }' >workspace.blood
echo 'Package { name: "bquic" }' >bquic/package.blood
q="$root/blood/net/iroh/quic"
cp "$q/wire.blood" "$q/varint.blood" "$q/packet_number.blood" "$here/wire_tests.blood" bquic/
mkdir -p apps/vproof
python3 "$here/stage.py" "$root" "$out"
"$b" --version
BLOOD_NO_VERDICT_CACHE=1 "$b" test bquic/wire_tests.blood >result 2>&1 || { cat result; exit 1; }
cat result
grep -q 'picked=2 executed=2 passed=2 failed=0 skipped=0 refused=0' result
