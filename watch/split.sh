#!/bin/sh
# Builds watch/Split.swift with a wrapper WITHOUT `public` (so that it is one module with it) and runs it in a booted
# watch simulator, headless.   watch/split.sh <libvulti_blood.a's folder> <headers> <UDID> <scratch folder> <vulti_ffi.swift, internal>
set -eu
here=$(cd "$(dirname "$0")" && pwd); lib=$1 headers=$2 udid=$3 out=$4 wrapper=$5; mkdir -p "$out"
nice -n 15 xcrun -sdk watchsimulator swiftc -O -wmo -swift-version 5 -parse-as-library -target arm64-apple-watchos10.4-simulator \
    -module-name Split -I "$headers" -L "$lib" -lvulti_blood "$wrapper" "$here/Split.swift" -Xlinker -dead_strip -o "$out/split"
codesign -s - -f "$out/split" 2>/dev/null
nice -n 15 xcrun simctl spawn "$udid" "$out/split"
