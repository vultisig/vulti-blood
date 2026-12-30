#!/bin/sh
# size.sh LIB.so ...: bytes as built, stripped as the Android Gradle plugin does it, and deflated (level 9 and 6, raw deflate as in a zip).
# Needs ANDROID_NDK_HOME. The files are not changed.
set -eu
strip=$(ls "$ANDROID_NDK_HOME"/toolchains/llvm/prebuilt/*/bin/llvm-strip)
t=$(mktemp -d); trap 'rm -rf "$t"' EXIT
printf '%-28s %12s %12s %12s %12s\n' library built stripped deflate-9 deflate-6
for f in "$@"; do
    "$strip" --strip-unneeded -o "$t/s" "$f"
    python3 -I - "$f" "$t/s" <<'P'
import os, sys, zlib
def z(b, n):
    c = zlib.compressobj(n, zlib.DEFLATED, -15); return len(c.compress(b) + c.flush())
b = open(sys.argv[2], "rb").read()
print("%-28s %12d %12d %12d %12d" % (os.path.basename(sys.argv[1]), os.path.getsize(sys.argv[1]), len(b), z(b, 9), z(b, 6)))
P
done
