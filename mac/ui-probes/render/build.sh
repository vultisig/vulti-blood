#!/bin/sh
# Builds the frame benchmarks: build.sh <checkout of vultisig/blood at vulti/ui-render> <output folder>
# <output>/ui-frames is Blood's; on a Mac also <output>/swift-frames. Needs blood 0.0.23 in PATH.
# Downloads nothing; the checkout is not changed.
set -eu
src=$(cd "${1:?blood checkout}" && pwd); here=$(cd "$(dirname "$0")" && pwd)
mkdir -p "${2:?output folder}"; out=$(cd "$2" && pwd)
export BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1
case "$(blood --version)" in "blood 0.0.23 "*) ;; *) echo "build: needs blood 0.0.23" >&2; exit 1 ;; esac
cd "$src" && blood build ui.frames.main --release -o "$out/ui-frames"
echo "built $out/ui-frames"
if [ "$(uname -s)" = Darwin ]; then
    xcrun swiftc -O -parse-as-library "$here/SwiftFrames.swift" -o "$out/swift-frames"
    echo "built $out/swift-frames"
fi
