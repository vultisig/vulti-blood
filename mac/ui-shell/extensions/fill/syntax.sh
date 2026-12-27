#!/bin/sh
# Reads the Objective-C where there is no Xcode, over the few declarations of shapes/, which are written by hand and not Apple's.
#   syntax.sh <a workspace that lib.sh made: stand or mac>
set -eu
here=$(cd "$(dirname "$0")" && pwd); ws=${1:?the workspace}
[ -f "$ws/vulti_fill.h" ] || { echo "syntax: no vulti_fill.h there" >&2; exit 2; }
# The stand-in's vulti_fill_stock takes no folder.
mkdir -p "$ws/for_syntax"
sed -E 's/vulti_fill_stock\(void\)/vulti_fill_stock(const uint8_t *, size_t); extern int64_t vulti_fill_unstock(const uint8_t *, size_t)/' "$ws/vulti_fill.h" > "$ws/for_syntax/vulti_fill.h"
for f in "$here/../AutoFill.m" "$here/stock.m"; do
    clang --target=arm64-apple-macos15.0 -ffreestanding -nostdlibinc -fsyntax-only -fobjc-arc -fblocks -Wall -Wextra -Werror -Wno-unused-parameter "-DVULTI_SHARED=\"$("$here/../../own-name.sh" SHARED)\"" -I "$here/shapes" -I "$ws/for_syntax" "$f"
done
echo "the Objective-C reads: yes"
