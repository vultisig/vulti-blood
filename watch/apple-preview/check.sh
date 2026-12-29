#!/bin/sh
# Run on the build host. The simulator step type-checks the drawing bridge
# against Blood's actual generated header and produces no signed bundle.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
out=${1:?empty scratch directory}
export BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1
: "${BLOOD_JOBS:=1}"
export BLOOD_JOBS
sh "$here/workspace.sh" "$out"
cd "$out"
blood --version
blood test apple
blood test apple --release
python3 "$here/headless.py"
case "$(uname -s)" in
    Darwin)
        sdk=$(xcrun --sdk watchsimulator --show-sdk-path)
        export BLOOD_WATCHOS_SIMULATOR_SDK="$sdk"
        blood build watch_apple_preview --target watchos-sim-arm64 --emit staticlib \
            --rt-prefix vulti_watch_preview --emit-header watch.h -o libwatch.a
        xcrun --sdk watchsimulator swiftc -target arm64-apple-watchos10.4-simulator \
            -sdk "$sdk" -import-objc-header watch.h -parse-as-library -typecheck "$here/Canvas.swift"
        ;;
    Linux)
        blood build watch_apple_preview --emit staticlib --rt-prefix vulti_watch_preview \
            --emit-header watch.h -o libwatch.a
        "${CC:-cc}" -std=c11 -Werror -Wall -Wl,--gc-sections -I. "$here/fixture.c" libwatch.a -lm -ldl -pthread -o check
        ./check
        ;;
    *) echo "Use Linux or an Apple silicon Mac with Xcode" >&2; exit 2;;
esac
