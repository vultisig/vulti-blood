#!/bin/sh
# Run after the type check in a fresh preview workspace. Link only a probe.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
platform=${1:?watchsimulator or watchos}
case "$platform" in
    watchsimulator) triple=arm64-apple-watchos10.4-simulator; expected=watchossimulator; number=9 ;;
    watchos) triple=arm64-apple-watchos26.0; expected=watchos; number=4 ;;
    *) echo 'Expected watchsimulator or watchos' >&2; exit 2 ;;
esac
test -f watch.h && test -s libwatch.a || exit 1
out=watch-link.dylib
test ! -e "$out" || { echo "Use a fresh workspace" >&2; exit 1; }
sdk=$(xcrun --sdk "$platform" --show-sdk-path)
# Keep all four C entry points live even if Swift changes its call sites.
set --
for op in draw tap present request; do
    set -- "$@" -Xlinker -u -Xlinker "_vulti_watch_preview_$op"
done
xcrun --sdk "$platform" swiftc -target "$triple" -sdk "$sdk" \
    -parse-as-library -emit-library -module-name WatchLinkProbe \
    -import-objc-header watch.h "$here/Canvas.swift" libwatch.a \
    -Xlinker -no_adhoc_codesign -Xlinker -undefined -Xlinker error "$@" -o "$out"
test -s "$out"
test "$(xcrun lipo -archs "$out")" = arm64
xcrun otool -l "$out" >watch-link.commands
awk -v target="$expected" -v number="$number" '
    $1=="cmd" && $2=="LC_CODE_SIGNATURE" { signed_image=1 }
    $1=="cmd" && $2=="LC_BUILD_VERSION" { versions++ }
    $1=="platform" && (tolower($2)==target || $2==number) { matched++ }
    END { exit (signed_image || versions!=1 || matched!=1) }
' watch-link.commands || { echo "Expected an unsigned $platform image" >&2; exit 1; }
xcrun nm -gU "$out" >watch-link.symbols
for op in draw tap present request; do
    awk -v want="_vulti_watch_preview_$op" '
        $NF==want && $(NF-1)=="T" { count++ }
        END { exit (count!=1) }
    ' watch-link.symbols || { echo "Expected one exported $op" >&2; exit 1; }
done
echo "Unsigned $platform arm64 preview link passed with four Blood exports"
