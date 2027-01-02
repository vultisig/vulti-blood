#!/bin/sh
# The bundle's two extensions, small: VultiAutoFill.appex over the app's own library (one/build.sh) with no copy of the core or of the translations, and
# VultiSafari.appex with the browser files that the app installs for the other browsers too. For mac/ui-shell/bundle.sh --plugin.
#   BLOOD_STD_STORE=… plugins.sh --browser EXTENSION [--one FOLDER --profile AUTOFILL.provisionprofile] --sign CERTIFICATE [--exports] OUT
#     --browser   blood/ext/browser
#     --one       what one/build.sh made with "mac"; without it, or without a profile for the id, AutoFill is left out: macOS would not start it
#                 A release build (VB_KIND=release) has it without a profile too, signed for this Mac only and without what only a profile allows:
#                 release/mac-sign.sh lays the profile in and signs with the whole entitlements
#     --entitlements FOLDER   the whole entitlements of each extension, for that step
#     --exports   with bundle.sh --exports, for the owner's bundle alone: AutoFill's says that its app takes what other apps export
#     OUT         a new folder
# The ids are those of blood/ui_app/core/own_name.blood: <ID>.safari and <ID>.autofill, and its TEAM (in a release build VULTI_TEAM). Installs and registers nothing.
# Elsewhere than on a Mac: Safari's library is made and tested, the browser files are made, and the Objective-C is read over hand-written shapes.
set -eu
here=$(cd "$(dirname "$0")" && pwd); root=$(git -C "$here" rev-parse --show-toplevel); shell=$root/mac/ui-shell
one= profile= entitlements= sign= browser= out= exports=
while [ $# -gt 0 ]; do
    case "$1" in
        --one) one=$(cd "${2:?}" && pwd); shift 2 ;; --profile) profile=${2:?}; shift 2 ;; --sign) sign=${2:?}; shift 2 ;; --browser) browser=${2:?}; shift 2 ;;
        --entitlements) mkdir -p "${2:?}"; entitlements=$(cd "$2" && pwd); shift 2 ;;
        --exports) exports='<key>SupportsCredentialExchange</key><true/><key>SupportedCredentialExchangeVersions</key><array><string>1.0</string></array>'; shift ;;
        --*) echo "plugins: unknown option $1" >&2; exit 1 ;; *) out=$1; shift ;;
    esac
done
[ -n "$out" ] && [ -n "$browser" ] && [ ! -e "$out" ] || { echo "plugins: --browser EXTENSION, and a new folder" >&2; exit 1; }
export BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1
"$root/scripts/compiler.sh" plugins
vb_root=$root; . "$root/release/lib.sh"      # the version and the build number: of two copies of an extension macOS starts the higher
team=$("$shell/own-name.sh" TEAM); id=$("$shell/own-name.sh" ID); name=$("$shell/own-name.sh" NAME); group=$team.$("$shell/own-name.sh" SHARED)
mkdir -p "$out"; out=$(cd "$out" && pwd); src=$(mktemp -d "$out/src.XXXXXX"); trap 'rm -rf "$src"' EXIT

mkdir "$src/ext" "$src/helpers"; cp -R "$root/blood/ext/safari" "$src/ext/"; cp -R "$root/blood/helpers/relay" "$src/helpers/"
echo 'Workspace { members: ["helpers/relay", "ext/safari"] }' > "$src/workspace.blood"
(cd "$src" && blood test safari && blood build safari --release ${VB_PACKAGED:+--strip-blame} --opt z --emit staticlib --rt-prefix vulti_safari --emit-header vulti_safari.h -o libvulti_safari.a)
python3 -I "$shell/extension/own.py" make "$browser" "$src/own"
# Without node the comments stay in: larger, and the same program.
if command -v node > /dev/null; then node --expose-internals "$here/browser/slim.mjs" "$src/own" "$src/browser"; else cp -R "$src/own" "$src/browser"; fi
if [ "$(uname -s)" != Darwin ]; then
    clang --target=arm64-apple-macos15.0 -ffreestanding -nostdlibinc -fsyntax-only -fobjc-arc -fblocks -Wall -Wextra -Werror -Wno-unused-parameter \
        -I "$shell/extensions/fill/shapes" -I "$here/safari/shapes" -I "$src" "$here/safari/Safari.m"
    mv "$src/browser" "$out/browser"; echo "that is all that can be done here: the browser files are in $out/browser, Safari.m reads; the rest needs a Mac"; exit 0
fi
[ -n "$sign" ] || { echo "plugins: --sign is needed: macOS loads no unsigned extension" >&2; exit 1; }

plist='<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>'
info() { # program, id, extension point, class, more of NSExtension
    cat <<P
$plist
    <key>CFBundleDevelopmentRegion</key><string>en</string>
    <key>CFBundleDisplayName</key><string>$name</string>
    <key>CFBundleExecutable</key><string>$1</string>
    <key>CFBundleIconFile</key><string>AppIcon</string>
    <key>CFBundleIconName</key><string>AppIcon</string>
    <key>CFBundleIdentifier</key><string>$2</string>
    <key>CFBundleInfoDictionaryVersion</key><string>6.0</string>
    <key>CFBundleLocalizations</key><array><string>en</string><string>de</string><string>es</string><string>fr</string><string>it</string><string>ja</string><string>ko</string><string>nl</string><string>pl</string><string>pt-BR</string><string>zh-Hans</string></array>
    <key>CFBundleName</key><string>$1</string>
    <key>CFBundlePackageType</key><string>XPC!</string>
    <key>CFBundleShortVersionString</key><string>$VB_VERSION</string>
    <key>CFBundleVersion</key><string>$VB_BUILD</string>
    <key>LSMinimumSystemVersion</key><string>15.0</string>
    <key>NSExtension</key><dict><key>NSExtensionPointIdentifier</key><string>$3</string><key>NSExtensionPrincipalClass</key><string>$4</string>$5</dict>
    <key>VultiAppGroup</key><string>$group</string>
    <key>VultiSharedKeychainGroup</key><string>$group</string>
</dict></plist>
P
}
clang() { xcrun clang -arch arm64 -mmacosx-version-min=15.0 -fobjc-arc -fapplication-extension -Oz -Wall -Wextra -Wno-unused-parameter $(vb_cflags) -Wl,-dead_strip -e _NSExtensionMain "$@" "$here/../ui-shell/no_dumps_apple.c"; }
finish() { # program, class, more entitlements
    x=$out/$1.appex
    says() { echo "$plist"; echo "<key>com.apple.security.app-sandbox</key><true/><key>com.apple.security.application-groups</key><array><string>$group</string></array>$1</dict></plist>"; }
    [ -z "$entitlements" ] || { says "$3" > "$entitlements/$1.entitlements"; plutil -lint -s "$entitlements/$1.entitlements"; }
    # AutoFill without a profile: what only one allows is not asked for.
    if [ "$1" = VultiAutoFill ] && [ -z "$profile" ]; then says ""; else says "$3"; fi > "$src/$1.entitlements"
    plutil -lint -s "$x/Contents/Info.plist" "$src/$1.entitlements"
    # The class before its name goes: Apple's NSExtensionMain looks it up by that.
    nm -a "$x/Contents/MacOS/$1" | grep -q "_OBJC_CLASS_\$_$2" || { echo "plugins: $1 has no class $2" >&2; exit 1; }
    strip -x "$x/Contents/MacOS/$1"
    codesign --force --options runtime --timestamp=none --sign "$sign" --entitlements "$src/$1.entitlements" "$x"
    codesign --verify --strict "$x"
    if ! { vb_release && vb_replaces; } && grep -raqE "org\.vulti\.(app|mac|shared)|5BP27CHH4Y|com\.vulti\.host" "$x"; then echo "plugins: a name of the real app is in $1" >&2; exit 1; fi
    echo "made and signed: $x, $(find "$x" -type f -exec stat -f %z {} + | awk '{s+=$1}END{print s}') bytes, its program $(stat -f %z "$x/Contents/MacOS/$1")"
}

# The app's own icon, by the same call as bundle.sh's: without one the system's lists show an empty square for an extension.
mkdir "$src/icon"
if [ "$(python3 "$here/../../release/look.py" --say)" = gold ]; then cp "$(python3 "$here/../../release/look.py" file mac/ui-shell/LabRed.icns)" "$src/icon/AppIcon.icns"
else xcrun actool "$shell/AppIcon.icon" --compile "$src/icon" --app-icon AppIcon --target-device mac --minimum-deployment-target 15.0 --platform macosx --output-partial-info-plist "$src/icon.plist" --include-all-app-icons; fi
rm -f "$src/icon/"*.plist; [ -n "$(ls "$src/icon")" ] || { echo "plugins: actool made no icon" >&2; exit 1; }

x=$out/VultiSafari.appex; mkdir -p "$x/Contents/MacOS"; mv "$src/browser" "$x/Contents/Resources"; cp "$src/icon/"* "$x/Contents/Resources/"
clang "$here/safari/Safari.m" -I "$src" "$src/libvulti_safari.a" -framework AppKit -framework Foundation -framework SafariServices -o "$x/Contents/MacOS/VultiSafari"
info VultiSafari "$id.safari" com.apple.Safari.web-extension VultiSafariHandler "" > "$x/Contents/Info.plist"
finish VultiSafari VultiSafariHandler ""

[ -n "$one" ] && { [ -n "$profile" ] || vb_release; } || { echo "no --one or no --profile: AutoFill is left out"; exit 0; }
x=$out/VultiAutoFill.appex; mkdir -p "$x/Contents/MacOS" "$x/Contents/Resources"; cp "$src/icon/"* "$x/Contents/Resources/"
if [ -n "$profile" ]; then
# The profile must be for this very id, or macOS never starts it and says nothing.
security cms -D -i "$profile" > "$src/profile.plist"
has=$(/usr/libexec/PlistBuddy -c 'Print :Entitlements:com.apple.application-identifier' "$src/profile.plist")
case "$has" in "$team.$id.autofill"|"$team.*") ;; *) echo "plugins: the profile is for $has, not $team.$id.autofill" >&2; exit 1 ;; esac
cp "$profile" "$x/Contents/embedded.provisionprofile"
fi
clang "$shell/extensions/AutoFill.m" -I "$one" "$one/libvulti_blood.dylib" -Wl,-rpath,@executable_path/../../../../Frameworks -framework AppKit -framework Foundation -framework AuthenticationServices -o "$x/Contents/MacOS/VultiAutoFill"
info VultiAutoFill "$id.autofill" com.apple.authentication-services-credential-provider-ui VultiAutoFill \
    '<key>NSExtensionAttributes</key><dict><key>ASCredentialProviderExtensionCapabilities</key><dict><key>ProvidesPasswords</key><true/><key>ProvidesPasskeys</key><true/><key>ProvidesOneTimeCodes</key><true/>'"$exports"'</dict></dict>' > "$x/Contents/Info.plist"
finish VultiAutoFill VultiAutoFill "<key>com.apple.application-identifier</key><string>$team.$id.autofill</string><key>com.apple.developer.team-identifier</key><string>$team</string><key>keychain-access-groups</key><array><string>$group</string></array><key>com.apple.developer.authentication-services.autofill-credential-provider</key><true/>"
