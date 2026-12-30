#!/bin/sh
# check.sh TOOLKIT [file.m ...]     reads Objective-C without Xcode: names, types and methods against ./stubs, which are NOT Apple's headers.
# TOOLKIT is pkg/ui of vultisig/blood. Without files: the toolkit's BloodView.m and this folder's main.m and drive.m. On a Mac build.sh asks the real SDK.
# TARGET=arm64-apple-ios17.4-simulator reads what only the simulator has.
set -eu
here=$(cd "$(dirname "$0")" && pwd); ui=${1:?pkg/ui of the toolkit}; shift
[ $# -gt 0 ] || { sh "$here/first-page.sh" "$ui"; set -- "$ui/ios/BloodView.m" "$here/../drive.m"; }     # main.m: first-page.sh
for f in "$@"; do
    ${CLANG:-clang} -x objective-c -std=c23 -fobjc-arc -fblocks -ffreestanding -target "${TARGET:-arm64-apple-ios17.4}" -Wall -Wextra -Werror -Wno-incompatible-sysroot -DVB_DRIVE -nostdlibinc \
        -I"$here/stubs" -I"$here" -I"$ui/ios" -I"$ui/mac" -I"$ui" -fsyntax-only "$f"
    echo "read: $(basename "$f")"
done
