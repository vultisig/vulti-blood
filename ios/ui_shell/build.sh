#!/bin/sh
# build.sh sim|device OUT      makes "OUT/Vulti Blood.app" without an Xcode project. On a Mac with Xcode. Nothing is installed, registered or launched.
#   BLOOD_SRC         a clone of vultisig/blood that has workspace.sh's PIN      BLOOD_STD_STORE   the compiler's own std: blood build --std-store FOLDER, in the tree of release/pins' BLOOD_COMPILER
#   WORDS             i18n/words of vultisig/vulti at VULTI_SRC of release/pins, as every release has them; without it the app speaks English
#   VB_DEBUG=1        not stripped, with every name in it
#   VB_METALLIB       1: the build fails if the shaders cannot be compiled here. 0: they are left for the app's first start. Unset: compiled where this Mac can.
#   VB_LOOKS=1        a test build that looks for news while it is out of sight, to measure its battery (reports/net/phone-away.md).
#   VB_WATCH_APP      a built watch app (watch/drop-in.sh, then xcodebuild) to put in, as <the iPhone app's id>.watch (watch/embed.py).
#                     Without VB_WATCH_APP there is none in it, and it still talks with one that a watch has.
#   sim: signed for this Mac alone, with drive.m in it. device: NOT signed; it cannot be installed like that.
set -eu
die() { echo "build: $*" >&2; exit 1; }
kind=${1:-} out=${2:?sim or device, and the folder to make}; here=$(cd "$(dirname "$0")" && pwd); root=$(cd "$here/../.." && pwd)
vb_root=$root; . "$root/release/lib.sh"
case "$kind" in
    sim) sdk=iphonesimulator target=arm64-apple-ios17.4-simulator blood=ios-sim-arm64 extra=-DVB_DRIVE more="$here/drive.m" platform=iPhoneSimulator ;;
    device) export VB_ENCLAVE=1; sdk=iphoneos target=arm64-apple-ios17.4 blood=ios-arm64 extra= more= platform=iPhoneOS ;;
    *) die "sim or device" ;;
esac
case "$out" in /Applications*) die "not there" ;; esac
mkdir -p "$out"; out=$(cd "$out" && pwd); w=$out/work; o=$out/objects-$kind
mkdir -p "$w" "$o"; "$here/workspace.sh" "$w"; ui=$w/pkg/ui
# Use the platform identity assembled by release/names.py.
own() { sed -n "s/^pub const $1: str = \"\(.*\)\"$/\1/p" "$w/app/core/own_name.blood"; }
name=$(own NAME) id=$(own PHONE_ID); [ -n "$id" ] || id=$(own ID)
# Shut both ways: the released app's id, that one alone, with the owner's switch, and the experiment's without it.
case "${REPLACES_RELEASED:-}:$id" in yes:org.vulti.app|:org.vulti.blood|:org.vulti.blood.*) ;; *) die "the id $id does not go with REPLACES_RELEASED=${REPLACES_RELEASED:-}" ;; esac
[ "$kind $id" != "sim org.vulti.app" ] || die "no simulator gets the released app's id"
app="$out/$name.app"
if [ "$sdk" = iphoneos ]; then sh "$here/check-device.sh" "$w"; fi
(cd "$w" && blood build app --target "$blood" ${VB_PACKAGED:+--strip-blame} --emit staticlib --emit-header "$o/BloodApp.h" -o "$o/libapp.a")
python3 "$root/checks/notices/parts.py" linked ios "$o/libapp.a"
looks=; [ "${VB_LOOKS:-}" != 1 ] || { extra="$extra -DVB_LOOKS" looks='-framework BackgroundTasks'; }
capture=$(vb_name CAPTURE)      # release/capture: "allowed" leaves out main.m's cover in the app switcher
cc() { xcrun -sdk "$sdk" clang -target "$target" "-DVB_CAPTURE_$capture=1" "$@"; }
if vb_release; then more="$more $w/app/no_switches.c"; fi
for f in "$ui/ios/BloodView.m" "$ui/mac/metal_mac.m" "$here/main.m" "$here/WatchSeam.m" "$root/mac/ui-shell/no_dumps_apple.c" $more; do
    cc -std=c23 -fobjc-arc -O2 -Wall -Wextra $extra -I"$o" -I"$ui/ios" -I"$ui/mac" -I"$ui" -c "$f" -o "$o/$(basename "${f%.*}").o"
done
rm -rf "$app"; mkdir -p "$app"
swiftflags=
if [ "$kind" = device ]; then
    xcrun -sdk iphoneos swiftc -target "$target" -parse-as-library -O -c "$root/mac/ui-shell/keys/DeviceKeys.swift" -o "$o/DeviceKeys.o"
    swiftflags="-L$(dirname "$(xcrun -f swiftc)")/../lib/swift/iphoneos -L$(xcrun -sdk iphoneos --show-sdk-path)/usr/lib/swift -framework LocalAuthentication -framework CryptoKit -framework Security"
fi
if [ "$kind" = sim ] && [ -n "${VB_SIM_EXT:-}" ]; then
    test "$id" = org.vulti.blood || die "unexpected simulator identifier"
    cp -R "$VB_SIM_EXT/PlugIns" "$VB_SIM_EXT/Frameworks" "$app/"
    for ext in "$app"/PlugIns/*.appex; do
        plutil -replace CFBundleVersion -string 41 "$ext/Info.plist"
        codesign --force --sign - "$ext"
    done
    python3 - "$VB_SIM_EXT/work/VultiAutoFill.entitlements" "$o/sim.plist" <<'PYENT'
import sys,plistlib
p=plistlib.load(open(sys.argv[1],'rb'))
assert p['application-identifier']=='243DQ8379V.org.vulti.blood.autofill'
p['application-identifier']='243DQ8379V.org.vulti.blood'
p['keychain-access-groups'].insert(0,p['application-identifier'])
plistlib.dump(p,open(sys.argv[2],'wb'))
PYENT
    swiftflags="-Wl,-sectcreate,__TEXT,__entitlements,$o/sim.plist"
fi
objects=$(cd "$o" && ls ./*.o)
# Smaller, with no other code in it (reports/handoff/ios/opt-1.md): local names and the table of where functions start go, equal functions are one.
# VB_DEBUG=1 leaves both that and `strip` out, for a build that a debugger and a crash report can read.
small=$(cat "$root/ios/link-flags"); [ -z "${VB_DEBUG:-}" ] || small=-Wl,-dead_strip
(cd "$o" && cc -fobjc-arc $small -Wl,-map,"$o/vulti-blood.map" $objects libapp.a $swiftflags $looks -framework UIKit -framework Foundation -framework Security -framework Metal -framework QuartzCore -framework CoreText -framework CoreGraphics \
    -framework LocalAuthentication -framework QuickLook -framework PhotosUI -framework AuthenticationServices -framework PDFKit -framework Vision -framework UserNotifications -framework AVFoundation -framework CoreMedia -framework ImageIO -framework UniformTypeIdentifiers -framework CoreVideo -framework IOSurface -framework WatchConnectivity -framework CoreBluetooth -framework NearbyInteraction -framework NetworkExtension -o "$app/vulti-blood")
if [ -n "${WORDS:-}" ]; then
    # Those of another version leave texts in English: refused.
    python3 -B "$root/blood/ui_app/words.py" --tables "$WORDS" >&2 || exit 1
    python3 "$root/blood/i18n/pack.py" "$WORDS" "$app/words.pack"
    if [ -f "$WORDS/en.json" ]; then
        mkdir -p "$app/words"
        cp "$WORDS/en.json" "$app/words/en.json"
    fi
fi
cp -R "$here"/voice/*.lproj "$app/"
# Whose work is in it, as the app's page "Open-source components" says it (checks/notices/parts.txt).
python3 "$root/checks/notices/parts.py" put ios "$app"
# Why it asks for the two radios, in the released app's words (watch/usage.py), after the other usage texts where the store's are there (apple-store/ios).
for f in "$here"/watch/usage/*.strings; do
    l=$(basename "$f" .strings); more=$root/apple-store/ios/$l.lproj/InfoPlist.strings; mkdir -p "$app/$l.lproj"
    { [ ! -f "$more" ] || cat "$more"; cat "$f"; } | sort -u > "$app/$l.lproj/InfoPlist.strings"
    plutil -lint "$app/$l.lproj/InfoPlist.strings" >/dev/null || die "the usage texts in $l"
done
usage() { sed -n "s/^$1 = \"\(.*\)\";$/\1/p" "$here/watch/usage/en.strings"; }
# The shaders, compiled here and not at the first start after an install, which they made some 0.6 s longer (reports/handoff/ios/opt-2.md). From the same
# text the host has in it, by the toolkit's script; the host finds the file by that text's hash, and compiles the text itself without it.
why=
case "${VB_METALLIB:-}" in
    0) why="VB_METALLIB=0" ;;
    *) if [ ! -f "$ui/ios/build-metallib.sh" ]; then why="this toolkit has no ios/build-metallib.sh"; else
           set +e; made=$(sh "$ui/ios/build-metallib.sh" "$kind" 17.4 "$app"); rc=$?; set -e
           case $rc in 0) echo "build: $(basename "$made"), $(wc -c < "$made" | tr -d ' ') bytes" ;; 3) why="this Mac has no Metal toolchain" ;; *) die "the shaders did not compile" ;; esac
       fi ;;
esac
[ -z "$why" ] || { [ "${VB_METALLIB:-}" != 1 ] || die "VB_METALLIB=1, and $why"; echo "build: the shaders will be compiled at the app's first start: $why"; }
cat > "$app/Info.plist" <<P
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>$id</string>
<key>CFBundleName</key><string>$name</string>
<key>CFBundleDisplayName</key><string>$name</string>
<key>VultiFolder</key><string>$name</string>
<key>VultiAppGroup</key><string>$(own PHONE_GROUP)</string>
<key>VultiCapture</key><string>$capture</string>
<key>CFBundleURLTypes</key><array><dict><key>CFBundleTypeRole</key><string>Editor</string><key>CFBundleURLName</key><string>$id.otpauth</string><key>CFBundleURLSchemes</key><array><string>otpauth</string></array></dict></array>
<key>NSFaceIDUsageDescription</key><string>Confirm your identity to unlock your test vault and approve protected actions.</string>
<key>NSCameraUsageDescription</key><string>Scan QR codes and take photos to add to Files.</string>
<key>NSNearbyInteractionUsageDescription</key><string>$(usage NSNearbyInteractionUsageDescription)</string>
<key>NSBluetoothAlwaysUsageDescription</key><string>$(usage NSBluetoothAlwaysUsageDescription)</string>
<key>CFBundleExecutable</key><string>vulti-blood</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleInfoDictionaryVersion</key><string>6.0</string>
<key>CFBundleShortVersionString</key><string>$VB_VERSION</string>
<key>CFBundleVersion</key><string>$VB_BUILD</string>
<key>NSLocalNetworkUsageDescription</key><string>Find other $name devices on this Wi-Fi network for pairing and vault sync.</string>
<key>NSBonjourServices</key><array><string>$(own SERVICE)</string><string>_vulti-check._tcp</string></array>
<key>CFBundleSupportedPlatforms</key><array><string>$platform</string></array>
<key>CFBundleDevelopmentRegion</key><string>en</string>
<key>CFBundleLocalizations</key><array><string>en</string><string>de</string><string>es</string><string>fr</string><string>it</string><string>ja</string><string>ko</string><string>nl</string><string>pl</string><string>pt-BR</string><string>zh-Hans</string></array>
<key>MinimumOSVersion</key><string>17.4</string>
<key>UIDeviceFamily</key><array><integer>1</integer></array>
<key>UIRequiredDeviceCapabilities</key><array><string>arm64</string><string>metal</string></array>
<key>UILaunchScreen</key><dict/>
<key>UISupportedInterfaceOrientations</key><array><string>UIInterfaceOrientationPortrait</string></array>
<key>CADisableMinimumFrameDurationOnPhone</key><true/>
<key>UIApplicationSceneManifest</key><dict><key>UIApplicationSupportsMultipleScenes</key><false/><key>UISceneConfigurations</key><dict>
<key>UIWindowSceneSessionRoleApplication</key><array><dict><key>UISceneConfigurationName</key><string>one</string><key>UISceneDelegateClassName</key><string>Scene</string></dict></array></dict></dict>
</dict></plist>
P
xcrun --sdk "$sdk" actool "$here/Assets.xcassets" --compile "$app" --platform "$sdk" --minimum-deployment-target 17.4 --target-device iphone --app-icon AppIcon --output-partial-info-plist "$o/icons.plist"
[ -z "$looks" ] || python3 "$root/ios/lab/looks.py" "$app/Info.plist" "$id" || exit 1
/usr/libexec/PlistBuddy -c "Merge '$o/icons.plist'" "$app/Info.plist"
# VB_WIFI_RIGHT=yes: Join is on a Wi-Fi network's page, to be looked at. A simulator joins nothing: what iOS says to it stands under the button.
[ "${VB_WIFI_RIGHT:-}" != yes ] || /usr/libexec/PlistBuddy -c "Add :VultiJoinsWifi string yes" "$app/Info.plist"
plutil -lint "$app/Info.plist" >/dev/null
# What iOS does not have, or does not want named.
xcrun nm -u "$app/vulti-blood" | grep -E '_(SecCode|SecStaticCode|SecRequirement|IOPM|IOService|IORegister|IODeregister|IOAllow|proc_pid|NSApplication|NSWorkspace)' && die "that is macOS's"
[ -n "${VB_DEBUG:-}" ] || { xcrun strip "$app/vulti-blood"; python3 "$root/ios/lab/stripped.py" "$app"; }
# From what the program calls; it stops at a call that is not public, or that has no reason written.
python3 "$root/apple-store/privacy.py" write "$app"
if [ -n "${VB_WATCH_APP:-}" ]; then
    python3 "$here/watch/embed.py" "$VB_WATCH_APP" "$app" || exit 1
    [ "$kind" = device ] || for a in "$app"/Watch/*.app; do codesign --force --sign - "$a"; done
fi
python3 "$root/apple-store/privacy.py" check "$app"
[ "$kind" = device ] || codesign --force --sign - "$app"
echo "made: $app ($id)"; ls -l "$app/vulti-blood" | awk -v how="${VB_DEBUG:+not }stripped" '{ print $5 " bytes, " how }'
