#!/bin/sh
# iphone.sh [DEVICE]      "Vulti Blood" (org.vulti.blood) for an iPhone, as a TEST build, from a clean checkout: the app, AutoFill, Share and, if it is given, the
# watch app. For made-up vaults only: no cryptographer has reviewed it. Xcode signs it for development with the team's managed profiles; nothing is uploaded.
# It goes OVER the installed org.vulti.blood, its vault and its keys. It installs nothing itself: it ends with the path, the SHA-256 and the lines that do,
# and writes first what is installed now, when DEVICE (udid or name, `xcrun devicectl list devices`) is given.
#   UPGRADE_TEST=yes     "Vulti Upgrade Test", org.vulti.blood.upgrade, and nothing of org.vulti.blood: the rehearsal of the update from the released app
#                        (reports/upgrade/in-place-on-devices.md), to go over the scratch 26.9 of checks/upgrade/scratch.py. Its ids have to be registered first.
#   VULTI_WATCH, VB_WATCH_ARCHS, VB_WATCH_FLOOR     the watch app (reports/production/TEST-NOW.md, "Apple Watch", after its step W4); without them there is none
# What it needs besides: Xcode with the iOS 26.2 SDK or later, signed in to the team; XcodeGen; see tools.sh for W, BLOOD_SRC, VULTI.
set -eu
. "$(dirname "$0")/tools.sh"
command -v xcodegen > /dev/null || die "XcodeGen is not on the PATH"
device=${1:-}; ID=$(say PHONE_ID)
if [ -n "$device" ]; then
    { echo "== what is installed now, before anything is changed ($(date -u +%Y-%m-%dT%H:%MZ))"; xcrun devicectl device info apps --device "$device" --bundle-id $ID; } > "$out/installed.txt" 2>&1 \
        || die "the iPhone does not answer: $out/installed.txt"
fi
sh "$root/ios/lab/project.sh" "$out/lab"
(cd "$out/lab/xcode" && xcodebuild -project VultiBlood.xcodeproj -scheme VultiBlood -configuration Release -destination generic/platform=iOS -derivedDataPath "$out/dd" \
    DEVELOPMENT_TEAM=$team -allowProvisioningUpdates build) > "$out/xcodebuild.txt" 2>&1 || { grep -E "error|FAILED" "$out/xcodebuild.txt" | head -30 >&2; die "Xcode did not build it: $out/xcodebuild.txt"; }
app=$out/dd/Build/Products/Release-iphoneos/VultiBlood.app; [ -d "$app" ] || die "no app at $app"
codesign --verify --deep --strict "$app"
get() { /usr/libexec/PlistBuddy -c "Print :$1" "$app/Info.plist"; }
[ "$(get CFBundleIdentifier)" = $ID ] || die "the app has another identifier"
[ "$(get CFBundleShortVersionString) $(get CFBundleVersion)" = "$VERSION $BUILD" ] || die "the app has another version than release/version"
python3 "$root/scripts/test-now/setup-codes.py" iphone "$app" || die "iOS would not offer it for setting up 2FA codes"
python3 "$root/apple-store/privacy.py" check "$app"
python3 "$root/ios/lab/stripped.py" "$app" || die "the app was not linked as ios/link-flags says"
for a in "$app" "$app"/Watch/*.app/words; do [ ! -d "$a" ] || for f in LICENSE NOTICE THIRD-PARTY-NOTICES.md; do [ -s "$a/$f" ] || die "$a has no $f"; done; done
capture=$(python3 "$root/release/names.py" --say CAPTURE); [ "$(get VultiCapture)" = "$capture" ] || die "the app was not built as release/capture says ($capture)"
[ "$capture" = allowed ] || die "the app keeps its screens out of screenshots (release/capture): a test build is for looking at together"
before="NOT READ, no DEVICE was given. Before installing: xcrun devicectl device info apps --device DEVICE --bundle-id $ID"
[ -z "$device" ] || before="$out/installed.txt        (copy it into your RESULTS first)"
cat <<X

commit   $(git -C "$root" rev-parse HEAD)
version  $VERSION
app      $app
program  $(shasum -a 256 "$app/VultiBlood" | cut -c1-64)
inside   $(cd "$app" && ls -d PlugIns/*.appex Watch/*.app 2> /dev/null | tr '\n' ' ')
screens  capture is $capture (release/capture)
before   $before

To install it, once what was there is in the RESULTS:
  xcrun devicectl device install app --device ${device:-DEVICE} "$app"
  xcrun devicectl device process launch --device ${device:-DEVICE} $ID
X
