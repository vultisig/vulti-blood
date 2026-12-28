#!/bin/sh
# read.sh FOLDER      reads ios/ext's Objective-C without Xcode, against stubs written by hand and vulti_fill.h of FOLDER (lib.sh). A wrong name is found, a wrong belief is not.
set -eu
here=$(cd "$(dirname "$0")" && pwd); h=${1:?a folder that lib.sh made}
for f in Panel AutoFill Share; do
    clang -x objective-c -std=c23 -fobjc-arc -fblocks -ffreestanding -target arm64-apple-ios17.4 -Wall -Wextra -Werror -Wunguarded-availability -Wno-incompatible-sysroot -nostdlibinc \
        -I"$here/stubs" -I"$here/../../ui_shell/check/stubs" -I"$h" -fsyntax-only "$here/../$f.m"
    echo "read: $f.m"
done
