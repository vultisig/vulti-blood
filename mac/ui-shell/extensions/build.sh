#!/bin/sh
# Two extensions: a class in Objective-C by clang over a Blood library each.
#   mac/ui-shell/extensions/build.sh --sign CERTIFICATE [--profile AUTOFILL.provisionprofile --words i18n/words [--id ID] [--exports]] [output folder]
#   --exports: AutoFill's says that its app takes other apps' exports (bundle.sh --exports); for the owner's bundle alone, never a probe's
#   BLOOD_SRC=<clone of vultisig/blood> BLOOD_STD_STORE=<std of the pinned compiler>: only AutoFill needs them (blood/ui_app/workspace.sh)
# Makes VultiSafari.appex and, with a profile for ID (org.vulti.blood.probe.autofill), VultiAutoFill.appex, signed, for mac/ui-shell/bundle.sh --plugin;
# and fill-stock, the probe bundle's program, which makes a vault of made-up logins for it. Safari's has no Swift; AutoFill's has the one file of CryptoKit
# (../keys, decision 36). Elsewhere than on a Mac: checks and tests what can be, and stops there. Installs and registers nothing.
# VULTI_SECURE_TIMESTAMP=1 asks Apple's timestamp service when signing for Developer ID.
set -eu
timestamp=--timestamp=none
if [ "${VULTI_SECURE_TIMESTAMP:-0}" = 1 ]; then timestamp=--timestamp; fi
here=$(cd "$(dirname "$0")" && pwd); root=$(cd "$here/../../.." && pwd)
exports= sign= profile= words= fillid=org.vulti.blood.probe.autofill out=$root/target/ui-shell/extensions
team=243DQ8379V; shared=$("$here/../own-name.sh" SHARED); group=$team.$shared
while [ $# -gt 0 ]; do
    case "$1" in
        --sign) sign=${2:?}; shift 2 ;;
        --profile) profile=${2:?}; shift 2 ;;
        --exports) exports='<key>SupportsCredentialExchange</key><true/><key>SupportedCredentialExchangeVersions</key><array><string>1.0</string></array>'; shift ;;
        --words) words=${2:?}; shift 2 ;;
        --id) fillid=${2:?}; shift 2 ;;
        --*) echo "build: unknown option $1" >&2; exit 1 ;;
        *) out=$1; shift ;;
    esac
done
case "$fillid" in org.vulti.blood.*autofill) ;; *) echo "build: $fillid is not the experiment's" >&2; exit 1 ;; esac
case "$exports$fillid" in '<'*.probe.*) echo "build: --exports is for the app's extension, not a probe's" >&2; exit 1 ;; esac
[ -z "$profile" ] || [ -f "$words/de.json" ] || { echo "build: --words FOLDER, or AutoFill speaks English alone" >&2; exit 1; }
export BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1
case "$(blood --version)" in "blood 0.0.27 "*) ;; *) echo "build: needs blood 0.0.27" >&2; exit 1 ;; esac
mkdir -p "$out"; out=$(cd "$out" && pwd); src=$(mktemp -d "$out/src.XXXXXX"); trap 'rm -rf "$src"' EXIT
cp -R "$root/blood/helpers/relay" "$root/blood/ui_ext" "$src/"
echo 'Workspace { members: ["relay", "ui_ext"] }' > "$src/workspace.blood"
cd "$src"
fill=$here/fill
if [ -n "${BLOOD_STD_STORE:-}" ]; then
    # What C sees of AutoFill's library, played on this machine; and on another than a Mac the Objective-C read, and the library compiled for one.
    "$fill/test.sh" "$src/stand"; "$fill/syntax.sh" "$src/stand"
    [ "$(uname -s)" = Darwin ] || "$fill/lib.sh" "$src/arm" arm
else echo "no BLOOD_STD_STORE: AutoFill's library is left out"; [ -z "$profile" ] || exit 1; fi
blood check ui_ext && blood test ui_ext
blood build ui_ext --release --emit staticlib --rt-prefix vulti_ext --emit-header "$src/ui_ext.h" -o "$src/libui_ext.a"
if [ "$(uname -s)" != Darwin ]; then echo "that is all that can be done here: the Objective-C and the libraries need a Mac"; exit 0; fi
[ -n "$sign" ] || { echo "build: --sign is needed: macOS loads no unsigned extension" >&2; exit 1; }

# NAME, the class, the extension point, the framework, the extra Info.plist keys
make_one() {
    x="$out/$1.appex"; id=$9
    rm -rf "$x"; mkdir -p "$x/Contents/MacOS" "$x/Contents/Resources"
    # The program starts in Apple's NSExtensionMain, which looks the class up by its name.
    # The .m is given itself, not in an archive, so the class stays although nothing calls it.
    xcrun clang -arch arm64 -mmacosx-version-min=15.0 -fobjc-arc -fapplication-extension -O2 -Wall -Wextra -Wno-unused-parameter -Wl,-dead_strip \
        "$here/$2.m" $7 -framework Foundation -framework "$4" -e _NSExtensionMain -o "$x/Contents/MacOS/$1"
    cat > "$x/Contents/Info.plist" <<P
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key><string>en</string>
    <key>CFBundleDisplayName</key><string>Vulti Blood Probe</string>
    <key>CFBundleExecutable</key><string>$1</string>
    <key>CFBundleIdentifier</key><string>$id</string>
    <key>CFBundleInfoDictionaryVersion</key><string>6.0</string>
    <key>CFBundleName</key><string>$1</string>
    <key>CFBundlePackageType</key><string>XPC!</string>
    <key>CFBundleShortVersionString</key><string>26.6</string>
    <key>CFBundleVersion</key><string>1</string>
    <key>LSMinimumSystemVersion</key><string>15.0</string>
    <key>NSExtension</key>
    <dict>
        <key>NSExtensionPointIdentifier</key><string>$3</string>
        <key>NSExtensionPrincipalClass</key><string>$5</string>
        $8
    </dict>
    <key>VultiAppGroup</key><string>$group</string>
    <key>VultiSharedKeychainGroup</key><string>$group</string>
</dict>
</plist>
P
    {
        echo '<?xml version="1.0" encoding="UTF-8"?>'
        echo '<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">'
        echo '<plist version="1.0"><dict><key>com.apple.security.app-sandbox</key><true/>'
        echo "<key>com.apple.security.application-groups</key><array><string>$group</string></array>"
        if [ "$6" = autofill ]; then
            cp "$profile" "$x/Contents/embedded.provisionprofile"
            echo "<key>com.apple.application-identifier</key><string>$team.$id</string><key>com.apple.developer.team-identifier</key><string>$team</string>"
            echo "<key>keychain-access-groups</key><array><string>$group</string></array>"
            echo '<key>com.apple.developer.authentication-services.autofill-credential-provider</key><true/>'
        fi
        echo '</dict></plist>'
    } > "$src/$6.entitlements"
    if [ "$6" = safari ]; then cp "$here"/safari-page/* "$x/Contents/Resources/"; else cp -R "$words" "$x/Contents/Resources/words"; fi
    plutil -lint -s "$x/Contents/Info.plist" "$src/$6.entitlements"
    codesign --force --options runtime "$timestamp" --sign "$sign" --entitlements "$src/$6.entitlements" "$x"
    codesign --verify --strict "$x" && echo "made and signed: $x"
    if nm -a "$x/Contents/MacOS/$1" | grep -q "_OBJC_CLASS_\$_$5"; then echo "it has the class $5: yes"; else echo "it has the class $5: NO"; exit 1; fi
    if otool -L "$x/Contents/MacOS/$1" | grep -qi swift; then echo "it links Swift: YES"; else echo "it links Swift: no"; fi
    if grep -raqE "org\.vulti\.(app|mac|shared)|5BP27CHH4Y" "$x"; then echo "a name of the real app is in it: YES"; exit 1; else echo "a name of the real app is in it: no"; fi
}
make_one VultiSafari Safari com.apple.Safari.web-extension SafariServices VultiSafariHandler safari "-I $src $src/libui_ext.a" "" org.vulti.blood.probe.safari
[ -n "$profile" ] || { echo "no --profile: AutoFill is left out, since macOS would not start it"; exit 0; }
# The profile must be for this very id, or macOS never starts it and says nothing.
security cms -D -i "$profile" > "$src/profile.plist"
has=$(/usr/libexec/PlistBuddy -c 'Print :Entitlements:com.apple.application-identifier' "$src/profile.plist")
case "$has" in "$team.$fillid"|"$team.*") ;; *) echo "build: the profile is for $has" >&2; exit 1 ;; esac
sdk=$(xcrun --show-sdk-path)
xcrun swiftc -swift-version 5 -O -parse-as-library -target arm64-apple-macos15.0 -sdk "$sdk" -module-name VultiKeys -emit-library -static "$here/../keys/DeviceKeys.swift" -o "$src/libvulti_keys.a"
"$fill/lib.sh" "$src/mac" mac; "$fill/lib.sh" "$src/stock" stock
with="-L$sdk/usr/lib/swift -L/usr/lib/swift -framework CryptoKit -framework LocalAuthentication -framework Security -framework CoreFoundation"
make_one VultiAutoFill AutoFill com.apple.authentication-services-credential-provider-ui AuthenticationServices VultiAutoFill autofill \
    "-I $src/mac $src/mac/libvulti_fill.a $src/libvulti_keys.a $with -framework AppKit" \
    '<key>NSExtensionAttributes</key><dict><key>ASCredentialProviderExtensionCapabilities</key><dict><key>ProvidesPasswords</key><true/><key>ProvidesPasskeys</key><true/><key>ProvidesOneTimeCodes</key><true/>'"$exports"'</dict></dict>' "$fillid"
xcrun clang -arch arm64 -mmacosx-version-min=15.0 -fobjc-arc -O2 -Wall -Wextra -Wl,-dead_strip "-DVULTI_SHARED=\"$shared\"" -I "$src/stock" "$fill/stock.m" "$src/stock/libvulti_fill.a" "$src/libvulti_keys.a" $with \
    -framework AppKit -framework AuthenticationServices -o "$out/fill-stock"
echo "made: $out/fill-stock"
