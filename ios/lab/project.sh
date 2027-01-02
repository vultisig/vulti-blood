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
# VB_WATCH_CORE=released: the released watch app as it is, with its own core (watch/project.py --rust, then that checkout's scripts/build-ios.sh): what an
# update in the released app's place carries until the Blood watch app has been tried on watches (reports/watch/upgrade.md).
VB_WATCH=NO; [ -z "${VULTI_WATCH:-}" ] || VB_WATCH=YES
# An iPhone app without a watch app takes the one on the watch away with its update (the simulators' pair, 2 January 2027); the watch's part of a
# vault then counts as lost. So there is none without one in the released app's place, nor for its rehearsal unless that very thing is what is tried: VB_NO_WATCH=yes.
if [ "$VB_WATCH" = NO ]; then
    if [ "${REPLACES_RELEASED:-}" = yes ]; then echo "No watch app (VULTI_WATCH): in the released app's place this iPhone app would take the one on the watch away" >&2; exit 1; fi
    if [ "${VB_TRIAL:-}" = upgrade ] && [ "${VB_NO_WATCH:-}" != yes ]; then echo "No watch app (VULTI_WATCH): the rehearsal would take the one on the watch away; VB_NO_WATCH=yes if that is what is tried" >&2; exit 1; fi
    echo "THERE IS NO WATCH APP IN IT: installed over an app that has one, it takes that one off the watch" >&2
fi
case "${VB_WATCH_CORE:=blood}" in
    blood) : "${VB_WATCH_ARCHS:=arm64}" "${VB_WATCH_FLOOR:=26.0}"; VB_WATCH_BINDINGS=bindings/blood VB_WATCH_KIT=bindings/blood/VultiBloodWatch.xcframework VB_WATCH_WORDS=bindings/blood/words made="watch/drop-in.sh" ;;
    released) : "${VB_WATCH_ARCHS:=arm64 arm64_32}" "${VB_WATCH_FLOOR:=10.0}"; VB_WATCH_BINDINGS=bindings/swift VB_WATCH_KIT=bindings/ios/VultiFFI.xcframework VB_WATCH_WORDS=i18n/words made="watch/project.py --rust, and its scripts/build-ios.sh," ;;
    *) echo "VB_WATCH_CORE=$VB_WATCH_CORE is neither blood nor released" >&2; exit 1 ;;
esac
export VB_WATCH VB_WATCH_ARCHS VB_WATCH_FLOOR VB_WATCH_BINDINGS VB_WATCH_KIT VB_WATCH_WORDS
# The watch app's id and team follow the iPhone app's, as release/names.py has them.
: "${VB_APP_ID:=$(vb_name PHONE_ID)}" "${VB_TEAM:=$(vb_name TEAM)}"; export VB_APP_ID VB_TEAM
if [ "$VB_WATCH" = YES ]; then
    VULTI_WATCH=$(cd "$VULTI_WATCH" && pwd)
    for f in apple/Watch/VultiWatchApp.swift "$VB_WATCH_BINDINGS/vulti_ffi.swift" "$VB_WATCH_WORDS/en.json" "$VB_WATCH_KIT/Info.plist" $([ "$VB_WATCH_CORE" = released ] || echo bindings/blood/words/THIRD-PARTY-NOTICES.md); do
        test -e "$VULTI_WATCH/$f" || { echo "No $f in VULTI_WATCH: run $made on $VULTI_WATCH first." >&2; exit 1; }
    done
    python3 "$here/watch-core.py" "$VULTI_WATCH" "$VB_WATCH_KIT" "$VB_APP_ID" $VB_WATCH_ARCHS
fi
unset SIGN PROFILES
VB_IOS_LINK=$(cat "$root/ios/link-flags"); export VB_IOS_LINK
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
(cd "$out/phone" && blood build app --target ios-arm64 ${VB_PACKAGED:+--strip-blame} --emit staticlib --emit-header "$out/phone/BloodApp.h" -o "$out/phone/libapp.a")
python3 "$root/checks/notices/parts.py" linked ios "$out/phone/libapp.a"
sh "$root/ios/ext/build.sh" device "$out/ioext"
fi
ln -s "$root" "$out/source"
mkdir -p "$out/xcode/words"
cp "$here"/*.plist "$here"/*.entitlements "$here"/*.yml "$out/xcode/"
python3 "$here/names.py" "$out/xcode"
# The icon, as ios/ui_shell/build.sh picks it: where the tree's own is the red AppIcon.icon, the released name gets its gold one. In this copy alone.
if grep -q '/AppIcon\.icon$' "$out/xcode/project.yml" && [ "$(vb_name LOOK)" = gold ]; then
    sed 's#source/mac/ui-shell/AppIcon\.icon$#source/release/gold/ios/ui_shell/Assets.xcassets#' "$out/xcode/project.yml" > "$out/project.yml"; mv "$out/project.yml" "$out/xcode/project.yml"
fi
icon=$(python3 "$root/checks/iphone_icon.py" project "$out/xcode") || exit 1
case "${REPLACES_RELEASED:-}${VB_DRY_RUN:-} $icon" in *yes*" red "*) echo "Under the released name the phone's project has another icon than the gold one: $icon" >&2; exit 1 ;; esac
[ "${VB_LOOKS:-}" != 1 ] || python3 "$here/looks.py" "$out/xcode/Info.plist" "$VB_APP_ID"
if [ "$VB_WATCH" = YES ]; then ln -s "$VULTI_WATCH" "$out/watch"; python3 "$here/watch-plist.py" "$VULTI_WATCH/apple/Watch/Info.plist" "$VB_APP_ID" "$out/xcode/VultiWatch.plist" "$(vb_name NAME)"; fi
python3 "$root/checks/notices/parts.py" put ios "$out/xcode/notices"
# The released watch app says nothing itself of whose work is in it: the released app's own list of its parts goes beside ours.
if [ "$VB_WATCH" = YES ] && [ "$VB_WATCH_CORE" = released ]; then cp "$VULTI_WATCH/site/licences.txt" "$out/xcode/notices/licences-watch.txt"; fi
python3 -B "$root/blood/ui_app/words.py" --tables "$words" >&2 || exit 1   # those of another version leave texts in English
python3 "$root/blood/i18n/pack.py" "$words" "$out/xcode/words.pack"
cp "$words/en.json" "$out/xcode/words/"
for f in "$root"/ios/ui_shell/watch/usage/*.strings; do
    l=$out/xcode/usage/$(basename "$f" .strings).lproj; mkdir -p "$l"; cp "$f" "$l/InfoPlist.strings"
done
[ -n "${VB_PROJECT_ONLY:-}" ] || python3 "$here/check-package.py" "$out"
(cd "$out/xcode" && xcodegen generate)
