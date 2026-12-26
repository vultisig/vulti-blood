#!/bin/sh
# What upstream's TrustStore.system() says on iOS. On a Mac with Xcode and a booted simulator: run.sh SCRATCH [host|ios-sim]
# `host` first: on macOS and Linux it says "... roots". Only `host` has ever been run where this was written (Linux).
set -eu
here=$(cd "$(dirname "$0")" && pwd); mkdir -p "$1"; o=$(cd "$1" && pwd); where=${2:-ios-sim}
rm -rf "$o/p"; mkdir "$o/p"; cp "$here"/*.blood "$here/package.lock" "$here/probe.c" "$o/p/"; cd "$o/p"
[ "${BLOOD_OFFLINE:-0}" = 1 ] || blood pkg fetch
case $where in
host)
    blood build rootsprobe --release --emit staticlib -o "$o/probe.a"
    cc probe.c "$o/probe.a" -pthread -lm -o "$o/probe" && "$o/probe" ;;
ios-sim)
    blood build rootsprobe --release --emit staticlib --target ios-sim-arm64 -o "$o/probe.a"
    xcrun --sdk iphonesimulator clang -target arm64-apple-ios17.4-simulator probe.c "$o/probe.a" -o "$o/probe"
    codesign -s - -f "$o/probe"
    xcrun simctl spawn booted "$o/probe" ;;
esac
