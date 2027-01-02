#!/bin/sh
# build.sh sim|device OUT      the iPhone app's library and its two extensions, without an Xcode project. On a Mac with Xcode. Nothing is installed, registered or launched.
#   OUT/Frameworks/VultiFill.framework     all of the app but its `main` (ios/ui_shell/program.m): the core is there once, for the app and both extensions
#   OUT/PlugIns/VultiAutoFill.appex, OUT/PlugIns/VultiShare.appex     over it
#   OUT/VultiFill.map     what each address of it was called. It is for whoever reads a crash, and is never put into an app
#   VB_DEBUG=1, VB_LOOKS=1   as for ios/ui_shell/build.sh, which calls this
#   BLOOD_SRC, BLOOD_STD_STORE   as for ios/ui_shell/build.sh       VB_APP_PATCHES   as there, if the app is built with others
#   VULTI     a clone of vultisig/vulti at 3f6bfc16: the reasons for Face ID in ten languages
#   SIGN      device: the certificate; PROFILES: a folder with autofill.mobileprovision and share.mobileprovision. Without them nothing is signed.
# ios/ui_shell/build.sh, or whoever makes the app: copy both folders into it, and sign it last. The words are the app's own (words.pack or words/).
set -eu
die() { echo "build: $*" >&2; exit 1; }
kind=${1:-} out=${2:?sim or device, and the folder to make}; here=$(cd "$(dirname "$0")" && pwd)
vb_root=$(cd "$here/../.." && pwd); . "$vb_root/release/lib.sh"
case "$kind" in
    sim) sdk=iphonesimulator target=arm64-apple-ios17.4-simulator platform=iPhoneSimulator ;;
    device) sdk=iphoneos target=arm64-apple-ios17.4 platform=iPhoneOS ;;
    *) die "sim or device" ;;
esac
[ ! -e "$out" ] || die "$out is there already"
mkdir -p "$out/PlugIns" "$out/Frameworks/VultiFill.framework"; out=$(cd "$out" && pwd); w=$out/work; mkdir "$w"

# The calls iOS makes into AutoFill.m, by the SDK's own headers: a method of another name is no error for a compiler, and never called.
kit=$(xcrun -sdk $sdk --show-sdk-path)/System/Library/Frameworks/AuthenticationServices.framework/Headers
for m in prepareCredentialListForServiceIdentifiers: prepareOneTimeCodeCredentialListForServiceIdentifiers: requestParameters: prepareInterfaceToProvideCredentialForRequest: \
    provideCredentialWithoutUserInteractionForRequest: performPasskeyRegistrationWithoutUserInteractionIfPossible: prepareInterfaceForPasskeyRegistration: \
    performSavePasswordRequestWithoutUserInteractionIfPossible: prepareInterfaceForSavePasswordRequest:; do
    grep -q "$m" "$kit/ASCredentialProviderViewController.h" || die "the SDK has no $m (it has to be iOS 26.2's or later)"
done

"$here/lib.sh" "$w/lib" "$kind"; lib=$w/lib
python3 "$vb_root/checks/notices/parts.py" linked ios "$lib/libvulti_fill.a"
own() { sed -n "s/^pub const $1: str = \"\(.*\)\"$/\1/p" "$lib/ws/app/core/own_name.blood"; }
name=$(own NAME) id=$(own PHONE_ID); [ -n "$id" ] || id=$(own ID)
shared=$(own SHARED) team=$(own TEAM)
# Shut both ways: the released app's id, that one alone, with the owner's switch, and the experiment's without it.
case "${REPLACES_RELEASED:-}:$id" in yes:org.vulti.app|:org.vulti.blood|:org.vulti.blood.*) ;; *) die "the id $id does not go with REPLACES_RELEASED=${REPLACES_RELEASED:-}" ;; esac
cc() { xcrun -sdk $sdk clang -target $target -std=c23 -fobjc-arc -fapplication-extension -Oz -Wall -Wextra -Wno-unused-parameter "$@"; }
head='<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>'
common() { # program, id, kind of bundle
    echo "$head"
    echo "<key>CFBundleIdentifier</key><string>$2</string><key>CFBundleName</key><string>$1</string><key>CFBundleExecutable</key><string>$1</string><key>CFBundlePackageType</key><string>$3</string>"
    echo "<key>CFBundleInfoDictionaryVersion</key><string>6.0</string><key>CFBundleShortVersionString</key><string>$VB_VERSION</string><key>CFBundleVersion</key><string>$VB_BUILD</string>"
    echo "<key>CFBundleSupportedPlatforms</key><array><string>$platform</string></array><key>MinimumOSVersion</key><string>17.4</string><key>UIDeviceFamily</key><array><integer>1</integer></array>"
}

# The device keys, over CryptoKit in the one Swift file that stays (decision 36).
xcrun -sdk $sdk swiftc -swift-version 5 -O -parse-as-library -application-extension -target $target -module-name VultiKeys -emit-library -static "$here/../../mac/ui-shell/keys/DeviceKeys.swift" -o "$w/libvulti_keys.a"

# Its symbols are the calls of vulti_fill.h and the panel's own. AuthenticationServices weakly: Blood's list for iOS names a class that is there from iOS 18 on
# (blood/ui_shell/listed.blood), and on 17.4 nothing would start.
f=$out/Frameworks/VultiFill.framework
# The app's host in Objective-C. It calls what only an app may (UIApplication), so it is not held to -fapplication-extension as Panel.m is: no extension calls any of it.
# The library says all the same that an extension may load it, or Apple's linker warns at each of the two.
ws=$lib/ws ui=$lib/ws/pkg/ui o=$w/objects; mkdir "$o"
host="$ui/ios/BloodView.m $ui/mac/metal_mac.m $vb_root/ios/ui_shell/main.m $vb_root/ios/ui_shell/WatchSeam.m" extra= looks=
if [ $kind = sim ]; then extra=-DVB_DRIVE host="$host $vb_root/ios/ui_shell/drive.m"; fi
if vb_release; then host="$host $ws/app/no_switches.c"; fi
if [ "${VB_LOOKS:-}" = 1 ]; then extra="$extra -DVB_LOOKS" looks="-framework BackgroundTasks"; fi
for m in $host; do      # release/capture and release/look: what main.m covers the app with in the app switcher
    xcrun -sdk $sdk clang -target $target "-DVB_CAPTURE_$(vb_name CAPTURE)=1" "-DVB_LOOK_$(vb_name LOOK)=1" -std=c23 -fobjc-arc -O2 -Wall -Wextra $extra -I"$lib" -I"$ui/ios" -I"$ui/mac" -I"$ui" -c "$m" -o "$o/$(basename "${m%.*}").o"
done
small=$(cat "$vb_root/ios/link-flags"); [ -z "${VB_DEBUG:-}" ] || small=-Wl,-dead_strip
# no_dumps_apple.c: in the framework that the app and every extension load, so in each of them (decision 63).
cc -dynamiclib -install_name @rpath/VultiFill.framework/VultiFill -I"$lib" "$here/Panel.m" "$here/../../mac/ui-shell/no_dumps_apple.c" "$o"/*.o "$lib/libvulti_fill.a" $small -Wl,-map,"$out/VultiFill.map" \
    -Wl,-exported_symbol,_vulti_ios_begin -Wl,-exported_symbol,_vulti_fill_\* -Wl,-exported_symbol,_vulti_sheet_\* -Wl,-exported_symbol,_Vulti\* -Wl,-exported_symbol,_OBJC_CLASS_\$_VultiPanel -Wl,-exported_symbol,_OBJC_METACLASS_\$_VultiPanel \
    -framework UIKit -framework Foundation -framework Security -framework LocalAuthentication -weak_framework AuthenticationServices -framework CoreFoundation -framework CryptoKit \
    -framework Metal -framework QuartzCore -framework CoreText -framework CoreGraphics -framework QuickLook -framework PhotosUI -framework PDFKit -framework Vision -framework UserNotifications -framework AVFoundation \
    -framework CoreMedia -framework ImageIO -framework UniformTypeIdentifiers -framework CoreVideo -framework IOSurface -framework WatchConnectivity -framework CoreBluetooth -framework NearbyInteraction $looks "$w/libvulti_keys.a" -L"$(xcrun -sdk $sdk --show-sdk-path)/usr/lib/swift" -Wl,-rpath,/usr/lib/swift -o "$f/VultiFill"
{ common VultiFill "$id.fill" FMWK; echo "</dict></plist>"; } > "$f/Info.plist"
python3 "$vb_root/apple-store/privacy.py" write "$f"

appex() { # program, class, last part of its id, folder in $VULTI/apple, reason for Face ID, extension point, attributes, more entitlements, more frameworks
    x=$out/PlugIns/$1.appex; mkdir "$x"
    { common "$1" "$id.$3" 'XPC!'
      echo "<key>CFBundleDisplayName</key><string>$name</string><key>CFBundleDevelopmentRegion</key><string>en</string>"
      echo "<key>CFBundleLocalizations</key><array>$(for l in en de es fr it ja ko nl pl pt-BR zh-Hans; do printf '<string>%s</string>' $l; done)</array>"
      echo "<key>NSFaceIDUsageDescription</key><string>$5</string><key>VultiAppGroup</key><string>group.$shared</string><key>VultiSharedKeychainGroup</key><string>$team.$shared</string>"
      echo "<key>NSExtension</key><dict><key>NSExtensionPointIdentifier</key><string>$6</string><key>NSExtensionPrincipalClass</key><string>$2</string><key>NSExtensionAttributes</key><dict>$7</dict></dict></dict></plist>"
    } > "$x/Info.plist"
    { echo "$head"; echo "<key>application-identifier</key><string>$team.$id.$3</string><key>com.apple.developer.team-identifier</key><string>$team</string>"
      echo "<key>com.apple.security.application-groups</key><array><string>group.$shared</string></array><key>keychain-access-groups</key><array><string>$team.$shared</string></array>$8</dict></plist>"; } > "$w/$1.entitlements"
    plutil -lint -s "$x/Info.plist" "$w/$1.entitlements"
    if [ -n "${VULTI:-}" ]; then
        strings="$VULTI/apple/$4"
        if [ "$4" = Share ] && [ ! -d "$strings" ]; then strings="$VULTI/apple/ShareAction"; fi
        for l in "$strings"/*.lproj; do cp -R "$l" "$x/"; done
    fi
    # In the simulator the entitlements lie in the program itself.
    more=; [ $kind = device ] || more="-Wl,-sectcreate,__TEXT,__entitlements,$w/$1.entitlements"
    cc -I"$lib" "$here/$4.m" "$f/VultiFill" $9 -framework UIKit -framework Foundation -e _NSExtensionMain -Wl,-rpath,@executable_path/../../Frameworks -Wl,-dead_strip $more -o "$x/$1"
    xcrun nm -a "$x/$1" | grep -q "_OBJC_CLASS_\$_$2" || die "$1 has no class $2"
    xcrun strip -x "$x/$1"
    python3 "$vb_root/apple-store/privacy.py" write "$x"
}
appex VultiAutoFill VultiAutoFill autofill AutoFill "Vulti checks it is you before filling a login." com.apple.authentication-services-credential-provider-ui \
    '<key>ASCredentialProviderExtensionCapabilities</key><dict><key>ProvidesPasswords</key><true/><key>ProvidesOneTimeCodes</key><true/><key>ProvidesPasskeys</key><true/><key>SupportsSavePasswordCredentials</key><true/></dict>' \
    '<key>com.apple.developer.authentication-services.autofill-credential-provider</key><true/>' "-framework AuthenticationServices"
appex VultiShare VultiShare share Share "Vulti checks it is you before showing a login." com.apple.share-services \
    '<key>NSExtensionActivationRule</key><dict><key>NSExtensionActivationSupportsWebURLWithMaxCount</key><integer>1</integer></dict>' "" ""

# Looked up by its name while it runs, it is not linked at all; linked, it has to be weakly.
names=$(xcrun nm -m "$f/VultiFill") && [ -n "$names" ] || die "nm says nothing of VultiFill"
if printf '%s\n' "$names" | grep 'OBJC_CLASS_\$_ASOneTimeCodeCredentialIdentity' | grep -qv weak; then die "iOS 17.4 could not start it: ASOneTimeCodeCredentialIdentity is not weak"; fi
# What iOS does not have, or an extension may not ask.
xcrun nm -u "$f/VultiFill" | grep -E '_(SecCode|SecStaticCode|SecRequirement|IOPM|IOService|IORegister|IODeregister|IOAllow|proc_pid|NSApplication|NSWorkspace|UIApplicationMain)' && die "that is macOS's, or the app's"
# The other one's names: here the released app's; in the released app's place the experiment's and its team's. The Mac's are wrong in both.
if [ "${REPLACES_RELEASED:-}" = yes ]; then others='org\.vulti\.blood|243DQ8379V'; else others='org\.vulti\.app|5BP27CHH4Y'; fi
if grep -raoE "org\.vulti\.(mac|shared)|$others" "$out/PlugIns" "$out/Frameworks"; then die "a name of another app is in it"; fi
if [ $kind = sim ]; then
    codesign --force --sign - "$f"; for x in "$out"/PlugIns/*.appex; do codesign --force --sign - "$x"; done
elif [ -n "${SIGN:-}" ]; then
    codesign --force --timestamp=none --sign "$SIGN" "$f"
    for n in AutoFill:autofill Share:share; do
        x=$out/PlugIns/Vulti${n%:*}.appex; cp "${PROFILES:?a folder with the two profiles}/${n#*:}.mobileprovision" "$x/embedded.mobileprovision"
        codesign --force --timestamp=none --sign "$SIGN" --entitlements "$w/Vulti${n%:*}.entitlements" "$x"
    done
else echo "build: not signed; it cannot be installed like that"; fi
for x in "$f/VultiFill" "$out/PlugIns/VultiAutoFill.appex/VultiAutoFill" "$out/PlugIns/VultiShare.appex/VultiShare"; do echo "$(stat -f %z "$x") bytes: ${x#"$out"/}"; done
