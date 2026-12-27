#!/bin/sh
# As watch/smoke.sh, with the wrapper given by its path (the form without `public`: reports/handoff/ios/watch-2.md)
# and -dead_strip, so the program holds only what Smoke.swift calls, as the watch app does.
#   watch/smoke-wrapper-local.sh <folder with libvulti_blood.a for watchos-sim-arm64> <headers folder> <UDID> <scratch folder> <vulti_ffi.swift>
# The simulator must be booted (xcrun simctl boot); no window is opened.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
lib=$1 headers=$2 udid=$3 out=$4 wrapper=$5; mkdir -p "$out"
nice -n 15 xcrun -sdk watchsimulator swiftc -O -parse-as-library -target arm64-apple-watchos10.4-simulator \
    -I "$headers" -L "$lib" -lvulti_blood "$wrapper" "$here/Smoke.swift" -Xlinker -dead_strip -o "$out/smoke"
codesign -s - -f "$out/smoke" 2>/dev/null
echo "smoke: $(stat -f %z "$out/smoke") bytes, $(nm "$out/smoke" | grep -cE ' [Tt] _vb_mac_[a-z0-9_]+$') vb_mac functions"
xcrun simctl spawn "$udid" "$out/smoke"
