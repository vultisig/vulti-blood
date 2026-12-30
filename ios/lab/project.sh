#!/bin/sh
# Generate the test phone project outside the checkout. No signing or install.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$here/../.." && pwd)
out=${1:?pass a new build directory}
: "${VULTI:?set VULTI to the reference checkout with i18n/words}"
words=${VULTI_WORDS:-$VULTI/i18n/words}
test -f "$words/en.json"
command -v xcodegen >/dev/null
mkdir "$out"
out=$(cd "$out" && pwd)
export VB_ENCLAVE=1 BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1
# The version, the identifier and the team that project.yml asks the environment for: release/version; the lab's names, or in a release build the
# owner's (VULTI_BUNDLE_ID, VULTI_TEAM), with no default.
vb_root=$root; . "$root/release/lib.sh"
VB_APP_ID=$(vb_id VULTI_BUNDLE_ID org.vulti.blood "the app's identifier"); VB_TEAM=$(vb_id VULTI_TEAM 243DQ8379V "the Apple team"); export VB_APP_ID VB_TEAM
unset SIGN PROFILES
case "$(blood --version)" in
    'blood 0.0.25 '*) ;;
    *) echo "Use the Vulti Blood 0.0.25 compiler for the device project." >&2; exit 1 ;;
esac
sh "$root/ios/ui_shell/workspace.sh" "$out/phone"
sh "$root/ios/ui_shell/check-device.sh" "$out/phone"
(cd "$out/phone" && blood build app --target ios-arm64 --emit staticlib --emit-header "$out/phone/BloodApp.h" -o "$out/phone/libapp.a")
sh "$root/ios/ext/build.sh" device "$out/ioext"
ln -s "$root" "$out/source"
mkdir -p "$out/xcode/words"
cp "$here"/*.plist "$here"/*.entitlements "$here/project.yml" "$out/xcode/"
python3 "$root/blood/i18n/pack.py" "$words" "$out/xcode/words.pack"
cp "$words/en.json" "$out/xcode/words/"
(cd "$out/xcode" && xcodegen generate)
