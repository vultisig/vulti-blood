#!/bin/sh
# Run on the build host. The Apple steps check and link the drawing bridge
# against Blood's actual generated header and produce no signed bundle.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
out=${1:?empty scratch directory}
host=$(uname -s)
if [ "$#" -gt 2 ] || { [ "$#" -eq 2 ] && [ "$2" != --device ]; }; then
    echo "Usage: sh check.sh SCRATCH [--device]" >&2
    exit 2
fi
if [ "$#" -eq 2 ] && [ "$host" != Darwin ]; then
    echo "The watchOS device check needs Xcode on an Apple silicon Mac" >&2
    exit 2
fi
export BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1
: "${BLOOD_JOBS:=1}"
export BLOOD_JOBS
sh "$here/workspace.sh" "$out"
cd "$out"
blood --version
blood test apple
blood test apple --release
python3 "$here/headless.py"
case "$host" in
    Darwin)
        if [ "$#" -eq 2 ]; then
            platform=watchos
            target=watchos-arm64
            triple=arm64-apple-watchos26.0
        else
            platform=watchsimulator
            target=watchos-sim-arm64
            triple=arm64-apple-watchos10.4-simulator
        fi
        sdk=$(xcrun --sdk "$platform" --show-sdk-path)
        if [ "$platform" = watchos ]; then
            export BLOOD_WATCHOS_SDK="$sdk"
        else
            export BLOOD_WATCHOS_SIMULATOR_SDK="$sdk"
        fi
        blood build watch_apple_preview --target "$target" --emit staticlib \
            --rt-prefix vulti_watch_preview --emit-header watch.h -o libwatch.a
        xcrun --sdk "$platform" swiftc -target "$triple" \
            -sdk "$sdk" -import-objc-header watch.h -parse-as-library -typecheck "$here/Canvas.swift"
        sh "$here/link.sh" "$platform"
        ;;
    Linux)
        blood build watch_apple_preview --emit staticlib --rt-prefix vulti_watch_preview \
            --emit-header watch.h -o libwatch.a
        "${CC:-cc}" -std=c11 -Werror -Wall -Wl,--gc-sections -I. "$here/fixture.c" libwatch.a -lm -ldl -pthread -o check
        ./check
        ;;
    *) echo "Use Linux or an Apple silicon Mac with Xcode" >&2; exit 2;;
esac
