#!/bin/sh
# Generate the test phone project outside the checkout. No signing or install.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$here/../.." && pwd)
vb_root=$root; . "$root/release/lib.sh"
out=${1:?pass a new build directory}
: "${VULTI:?set VULTI to the reference checkout with i18n/words}"
words=${VULTI_WORDS:-$VULTI/i18n/words}
test -f "$words/en.json"
command -v xcodegen >/dev/null || { echo "XcodeGen is not on the PATH." >&2; exit 1; }
mkdir "$out"
out=$(cd "$out" && pwd)
export VB_ENCLAVE=1 BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1
# VULTI_WATCH: a checkout of vultisig/vulti at v26.9 that watch/drop-in.sh has made the Blood watch app's, with the device's library in it. Without it the
# project has no watch app. VB_WATCH_ARCHS, VB_WATCH_FLOOR: what that library has; arm64_32 as well needs "arm64 arm64_32" and 10.0.
VB_WATCH=NO; [ -z "${VULTI_WATCH:-}" ] || VB_WATCH=YES
: "${VB_WATCH_ARCHS:=arm64}" "${VB_WATCH_FLOOR:=26.0}"; export VB_WATCH VB_WATCH_ARCHS VB_WATCH_FLOOR
# The watch app's id and team follow the iPhone app's, as project.yml has them.
of_app() { sed -n "s/^        $1: *//p" "$here/project.yml" | head -1; }
: "${VB_APP_ID:=$(of_app PRODUCT_BUNDLE_IDENTIFIER)}" "${VB_TEAM:=$(of_app DEVELOPMENT_TEAM)}"; export VB_APP_ID VB_TEAM
if [ "$VB_WATCH" = YES ]; then
    VULTI_WATCH=$(cd "$VULTI_WATCH" && pwd)
    for f in apple/Watch/VultiWatchApp.swift bindings/blood/vulti_ffi.swift bindings/blood/words/en.json bindings/blood/VultiBloodWatch.xcframework/Info.plist; do
        test -e "$VULTI_WATCH/$f" || { echo "No $f in VULTI_WATCH: run watch/drop-in.sh $VULTI_WATCH watchos-arm64 first." >&2; exit 1; }
    done
fi
unset SIGN PROFILES
VB_CAPTURE=$(vb_name CAPTURE); export VB_CAPTURE
# VB_LOOKS=1: the test build that looks for news while it is out of sight, to measure its battery (reports/net/phone-away.md).
VB_LOOKS_SET='VB_LOOKS_OFF=1' VB_LOOKS_LINK=; [ "${VB_LOOKS:-}" != 1 ] || VB_LOOKS_SET='VB_LOOKS=1' VB_LOOKS_LINK=' -framework BackgroundTasks'; export VB_LOOKS_SET VB_LOOKS_LINK
case "$([ -n "${VB_PROJECT_ONLY:-}" ] && echo "blood $VB_PIN_BLOOD none" || blood --version)" in
    "blood $VB_PIN_BLOOD "*) ;;
    *) echo "Use the Blood $VB_PIN_BLOOD of release/pins for the device project." >&2; exit 1 ;;
esac
# VB_PROJECT_ONLY=1: the project without its libraries, for check.sh on a computer without Xcode. It cannot be built.
if [ -n "${VB_PROJECT_ONLY:-}" ]; then
    mkdir -p "$out/phone/pkg/ui/ios" "$out/phone/pkg/ui/mac" "$out/ioext/Frameworks/VultiFill.framework"
    touch "$out/phone/pkg/ui/ios/BloodView.m" "$out/phone/pkg/ui/mac/metal_mac.m"
else
sh "$root/ios/ui_shell/workspace.sh" "$out/phone"
sh "$root/ios/ui_shell/check-device.sh" "$out/phone"
(cd "$out/phone" && blood build app --target ios-arm64 --emit staticlib --emit-header "$out/phone/BloodApp.h" -o "$out/phone/libapp.a")
python3 "$root/checks/notices/parts.py" linked ios "$out/phone/libapp.a"
sh "$root/ios/ext/build.sh" device "$out/ioext"
fi
ln -s "$root" "$out/source"
mkdir -p "$out/xcode/words"
cp "$here"/*.plist "$here"/*.entitlements "$here"/*.yml "$out/xcode/"
[ "${VB_LOOKS:-}" != 1 ] || python3 "$here/looks.py" "$out/xcode/Info.plist" "$VB_APP_ID"
if [ "$VB_WATCH" = YES ]; then ln -s "$VULTI_WATCH" "$out/watch"; python3 "$here/watch-plist.py" "$VULTI_WATCH/apple/Watch/Info.plist" "$VB_APP_ID" "$out/xcode/VultiWatch.plist"; fi
python3 "$root/checks/notices/parts.py" put ios "$out/xcode/notices"; python3 "$root/checks/notices/parts.py" put watch "$out/xcode/notices-watch"
python3 "$root/blood/i18n/pack.py" "$words" "$out/xcode/words.pack"
cp "$words/en.json" "$out/xcode/words/"
for f in "$root"/ios/ui_shell/watch/usage/*.strings; do
    l=$out/xcode/usage/$(basename "$f" .strings).lproj; mkdir -p "$l"; cp "$f" "$l/InfoPlist.strings"
done
[ -n "${VB_PROJECT_ONLY:-}" ] || python3 "$here/check-package.py" "$out"
(cd "$out/xcode" && xcodegen generate)
