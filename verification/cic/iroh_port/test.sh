#!/bin/sh
set -eu
here=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$1" && pwd)
b=${BLOOD_NET:-"$HOME/Dev/Vulti/blood-out/upstream-0.0.23/blood"}
out=$(mktemp -d)
trap 'rm -rf "$out"' EXIT
cd "$out"
python3 -B "$here/stage.py" "$root" "$out"
echo 'Workspace { members: ["iroh_relay"] }' >workspace.blood
mkdir iroh_relay
cp "$root/blood/net/iroh/relay/"*.blood iroh_relay/
"$b" --version
BLOOD_NO_VERDICT_CACHE=1 "$b" test iroh_relay >package.log 2>&1 || { cat package.log; exit 1; }
cat package.log
grep -q 'picked=29 executed=29 passed=29 failed=0 skipped=0 refused=0' package.log
sed -n '/^fn rust_action/,/^@derive/{ /^@derive/!p; }' apps/vproof/body.blood >>iroh_relay/relay_tests.blood
sed -n '/^fn step(/,$p' "$here/transition.blood" >>iroh_relay/relay_tests.blood
tail -n +2 "$here/port_tests.blood" >>iroh_relay/relay_tests.blood
BLOOD_NO_VERDICT_CACHE=1 "$b" test iroh_relay/relay_tests.blood >result 2>&1 || { cat result; exit 1; }
cat result
grep -q 'picked=15 executed=15 passed=15 failed=0 skipped=0 refused=0' result
