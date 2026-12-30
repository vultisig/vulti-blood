#!/bin/bash
# iroh_check.sh WORKSPACE OUT.exe      checks/net/iroh/app's test program for Windows, which checks/windows/relay.sh starts. As runner-build.sh: `blood`, BLOOD_SRC, BLOOD_STD_STORE, ARCH.
set -eu; root=$(cd "$(dirname "$0")/../.." && pwd) w=$1 out=$(realpath -m "$2")
python3 "$root/checks/net/iroh/app/stage.py" "$w"; rm "$w/package.lock"
# Upstream's `cbor` from beside the toolkit, as the app has it: nothing is fetched.
git -C "$BLOOD_SRC" archive HEAD pkg/cbor | tar -xf - -C "$w"; sed -i 's/name: "cbor", source: .Blood/name: "cbor"/' "$w/blood/net/tcaddr/package.blood"; sed -i 's/members: \[/members: ["pkg\/cbor", /' "$w/workspace.blood"
cd "$w"; blood build iroh_check.main.main --release --target "windows-$ARCH" -o "$out" > "$w/log" 2>&1 || { grep -v '^warning' "$w/log" | head -40; exit 1; }
