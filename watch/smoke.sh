#!/bin/sh
# Runs watch/Smoke.swift in a watch simulator of your own, headless, on the Blood core.
#   watch/smoke.sh <folder with libvulti_blood.a for watchos-sim-arm64> <headers folder> <UDID> <scratch folder>
# The simulator must be booted (xcrun simctl boot); no window is opened.
set -eu
here=$(cd "$(dirname "$0")" && pwd); root=$(cd "$here/.." && pwd)
lib=$1 headers=$2 udid=$3 out=$4; mkdir -p "$out"
nice -n 15 xcrun -sdk watchsimulator swiftc -O -parse-as-library -target arm64-apple-watchos10.4-simulator \
    -I "$headers" -L "$lib" -lvulti_blood "$root/mac/swift/DropIn/vulti_ffi.swift" "$here/Smoke.swift" -o "$out/smoke"
codesign -s - -f "$out/smoke" 2>/dev/null
xcrun simctl spawn "$udid" "$out/smoke"
