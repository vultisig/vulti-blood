#!/bin/sh
# build.sh OUTPUT-FOLDER       the Linux app and its two helpers, for any PC of 64 bits since about 2009 (x86-64-v2), checked to be so.
# ARCH=arm64: for a PC of 64 bits by Arm instead, from this one. BLOOD_CC has to be the compiler that linux/pkg/arm64.sh writes.
# Needs what workspace.sh needs. A cache of its own: one that was made for another processor must not be used.
set -eu
here=$(cd "$(dirname "$0")" && pwd); mkdir -p "$1"; out=$(cd "$1" && pwd)
# A build output under the checkout cannot also hold the .25 cache.
# Resolve an external cache before either the app or helpers change directory.
if [ -n "${BLOOD_CACHE_DIR:-}" ]; then
    BLOOD_CACHE_DIR=$(realpath -m "$BLOOD_CACHE_DIR")/linux-x86-64-v2
else
    BLOOD_CACHE_DIR=$out/cache-v2
fi
arch=${ARCH:-amd64} target=
case $arch in
    amd64) export BLOOD_CPU=x86-64-v2 ;;
    arm64) : "${BLOOD_CC:?the compiler that linux/pkg/arm64.sh writes}"; unset BLOOD_CPU; target="--target linux-arm64" BLOOD_CACHE_DIR=${BLOOD_CACHE_DIR%/*}/linux-arm64 ;;
    *) echo "build: ARCH is $arch: amd64 or arm64" >&2; exit 1 ;;
esac
export BLOOD_CACHE_DIR
rm -rf "$out/ws"; sh "$here/workspace.sh" "$out/ws" > "$out/ws.log" 2>&1 || { tail -5 "$out/ws.log" >&2; exit 1; }
# Where a header of the desktop is missing the toolkit builds a program that opens no window, and says nothing: told that they are there, it stops at the missing one.
sed -i '/linux: Link {/,/libs:/s/c_flags: \["-std=c23", /&"-DUI_LINUX_HAS_SHELL=1", "-DUI_LINUX_HAS_WGPU=1", "-DUI_LINUX_HAS_TEXT=1", "-DUI_LINUX_HAS_ATSPI=1", "-DUI_LINUX_HAS_XRANDR=1", /' "$out/ws/pkg/ui/package.blood"
grep -q 'DUI_LINUX_HAS_SHELL=1' "$out/ws/pkg/ui/package.blood" || { echo "build: pkg/ui/package.blood is not as expected" >&2; exit 1; }
(cd "$out/ws" && blood build --release ${VB_PACKAGED:+--strip-blame} $target app.main -o "$out/vulti-blood") > "$out/app.log" 2>&1 || { grep -v '^$' "$out/app.log" | head -40 >&2; exit 1; }
if [ "${VB_KIND:-test}" = release ]; then sh "$out/ws/pkg/ui/release.sh" check "$out/vulti-blood" || { echo "build: the toolkit's switches are in the program" >&2; exit 1; }; fi
sh "$here/helpers.sh" "$out/helpers"
[ "$arch" = arm64 ] || sh "$here/old_pc.sh" "$out/vulti-blood" "$out/helpers/vulti-mcp" "$out/helpers/vulti-native-host"
