#!/bin/sh
# Two extensions with no Swift: a class in Objective-C by clang over a Blood library.
#   mac/ui-shell/extensions/build.sh --sign CERTIFICATE [--profile AUTOFILL.provisionprofile] [output folder]
# Makes VultiSafari.appex and, with a profile for org.vulti.blood.probe.autofill, VultiAutoFill.appex, signed, for
# mac/ui-shell/bundle.sh --plugin. Elsewhere than on a Mac: checks and tests the Blood, builds the library for that machine, and
# stops there. Installs and registers nothing.
set -eu
here=$(cd "$(dirname "$0")" && pwd); root=$(cd "$here/../../.." && pwd)
sign= profile= out=$root/target/ui-shell/extensions
team=243DQ8379V; group=$team.org.vulti.blood.shared
while [ $# -gt 0 ]; do
    case "$1" in
        --sign) sign=${2:?}; shift 2 ;;
        --profile) profile=${2:?}; shift 2 ;;
        --*) echo "build: unknown option $1" >&2; exit 1 ;;
        *) out=$1; shift ;;
    esac
done
export BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1
case "$(blood --version)" in "blood 0.0.23 "*) ;; *) echo "build: needs blood 0.0.23" >&2; exit 1 ;; esac
mkdir -p "$out"; out=$(cd "$out" && pwd); src=$(mktemp -d "$out/src.XXXXXX"); trap 'rm -rf "$src"' EXIT
cp -R "$root/blood/helpers/relay" "$root/blood/ui_ext" "$src/"
echo 'Workspace { members: ["relay", "ui_ext"] }' > "$src/workspace.blood"
cd "$src"
blood check ui_ext && blood test ui_ext
blood build ui_ext --release --emit staticlib --rt-prefix vulti_ext --emit-header "$src/ui_ext.h" -o "$src/libui_ext.a"
if [ "$(uname -s)" != Darwin ]; then echo "the Blood library builds for this machine; the Objective-C and the macOS library need a Mac"; exit 0; fi
[ -n "$sign" ] || { echo "build: --sign is needed: macOS loads no unsigned extension" >&2; exit 1; }

# NAME, the class, the extension point, the framework, the extra Info.plist keys
make_one() {
    x="$out/$1.appex"; id=org.vulti.blood.probe.$6
    rm -rf "$x"; mkdir -p "$x/Contents/MacOS" "$x/Contents/Resources"
    # The program starts in Apple's NSExtensionMain, which looks the class up by its name.
    # The .m is given itself, not in an archive, so the class stays although nothing calls it.
    xcrun clang -arch arm64 -mmacosx-version-min=15.0 -fobjc-arc -fapplication-extension -O2 -Wall -Wextra -Wno-unused-parameter \
        -I "$src" "$here/$2.m" "$src/libui_ext.a" -framework Foundation -framework "$4" $7 -e _NSExtensionMain -o "$x/Contents/MacOS/$1"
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
            echo '<key>com.apple.developer.authentication-services.autofill-credential-provider</key><true/>'
        fi
        echo '</dict></plist>'
    } > "$src/$6.entitlements"
    if [ "$6" = safari ]; then cp "$here"/safari-page/* "$x/Contents/Resources/"; fi
    plutil -lint -s "$x/Contents/Info.plist" "$src/$6.entitlements"
    codesign --force --options runtime --timestamp=none --sign "$sign" --entitlements "$src/$6.entitlements" "$x"
    codesign --verify --strict "$x" && echo "made and signed: $x"
    if nm -a "$x/Contents/MacOS/$1" | grep -q "_OBJC_CLASS_\$_$5"; then echo "it has the class $5: yes"; else echo "it has the class $5: NO"; exit 1; fi
    if otool -L "$x/Contents/MacOS/$1" | grep -qi swift; then echo "it links Swift: YES"; else echo "it links Swift: no"; fi
}
make_one VultiSafari Safari com.apple.Safari.web-extension SafariServices VultiSafariHandler safari "" ""
if [ -n "$profile" ]; then
    make_one VultiAutoFill AutoFill com.apple.authentication-services-credential-provider-ui AuthenticationServices VultiAutoFill autofill "-framework AppKit" \
        '<key>NSExtensionAttributes</key><dict><key>ASCredentialProviderExtensionCapabilities</key><dict><key>ProvidesPasswords</key><true/></dict></dict>'
else
    echo "no --profile: AutoFill is left out, since macOS would not start it"
fi
