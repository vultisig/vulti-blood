#!/bin/sh
# release/mac.sh OUT      the Mac app and its disk image, signed for this Mac only ("-"). Called by release/build.sh.
# Needs a Mac with Xcode and node, and the pinned blood on the path with BLOOD_SRC and BLOOD_STD_STORE (release/README.md).
#   OUT/<name>.app            the app: its program, the app and AutoFill's rules in one library, the two helpers, the Safari and AutoFill extensions
#   OUT/<name>-…-local.dmg    the same app in a disk image
#   OUT/sign/                 for the owner's one command (release/owner/mac-sign.sh), which signs without building: the whole entitlements of each
#                             program that has any, and ORDER, what to sign and in which order
# **The app does not start as it lies here**: macOS loads the library only into a program of the same team, and "-" is no team; and AutoFill and the keys'
# group need a provisioning profile each. Info.plist is final all the same, so that nothing but signatures and profiles is changed after the check.
# Not claimed: otpauth: links (bundle.sh --links) and other apps' exports (--exports). Both are on the owner's word alone.
set -eu
here=$(cd "$(dirname "$0")" && pwd); vb_root=$(cd "$here/.." && pwd); . "$here/lib.sh"; . "$here/tools.sh"
vb_release || vb_die "release/build.sh mac starts this"
mkdir -p "${1:?the folder for the packages}"; out=$(cd "$1" && pwd); w=$out/work; rm -rf "$w"; mkdir -p "$w/src" "$out/sign"
# No file of ours may come into the checkout: a release build is of a commit.
export PYTHONDONTWRITEBYTECODE=1 SOURCE_DATE_EPOCH="$(vb_epoch)"
name=$("$vb_root/mac/ui-shell/own-name.sh" NAME); id=$("$vb_root/mac/ui-shell/own-name.sh" ID)
xcodebuild -version | tr '\n' ' '; echo "node $(node --version)"
step() { s=$(date +%s); n=$1; shift; "$@" > "$w/$n.log" 2>&1 || { tail -30 "$w/$n.log" >&2; vb_die "$n failed; $w/$n.log"; }; echo "release: $n, $(($(date +%s) - s)) s"; }
# The translators' words and the browsers' extension: the released app's, at the pinned commit.
src=$(vb_repo VULTI "$VB_PIN_VULTI_SRC"); git -C "$src" archive "$VB_PIN_VULTI_SRC" i18n/words extension | tar -xf - -C "$w/src"
step app sh "$vb_root/mac/ext/one/build.sh" "$w/one" mac
step helpers sh "$vb_root/mac/ui-shell/helpers.sh" --folder "$name" "$w/helpers"
step extensions sh "$vb_root/mac/ext/plugins.sh" --browser "$w/src/extension" --one "$w/one" --sign - --entitlements "$out/sign" "$w/plugins"
step bundle sh "$vb_root/mac/ui-shell/bundle.sh" --screens --exe "$w/one/vulti-app" --library "$w/one/libvulti_blood.dylib" --words "$w/src/i18n/words" \
    --helper "$w/helpers/vulti-mcp" --helper "$w/helpers/vulti-native-host" --plugin "$w/plugins/VultiSafari.appex" --plugin "$w/plugins/VultiAutoFill.appex" \
    --entitlements "$out/sign/app.entitlements" --sign - --out "$w/bundle"
mv "$w/bundle/$name.app" "$out/"
# From the inside out, as bundle.sh signs. What, its identifier, its entitlements in sign/, whether a profile goes in; "." is the app itself.
{
    echo "# what	identifier	entitlements	profile"
    echo "Contents/Frameworks/libvulti_blood.dylib	$id.vulti-blood	-	-"
    echo "Contents/MacOS/vulti-mcp	org.vulti.blood.mcp	-	-"
    echo "Contents/MacOS/vulti-native-host	org.vulti.blood.native-host	-	-"
    echo "Contents/PlugIns/VultiSafari.appex	$id.safari	VultiSafari.entitlements	-"
    echo "Contents/PlugIns/VultiAutoFill.appex	$id.autofill	VultiAutoFill.entitlements	autofill"
    echo ".	$id	app.entitlements	app"
} > "$out/sign/ORDER"
# ORDER is what bundle.sh did: each is there and has that identifier.
grep -v '^#' "$out/sign/ORDER" | while IFS='	' read -r what ident ents _; do
    codesign -dv "$out/$name.app/$what" 2>&1 | grep -qx "Identifier=$ident" || vb_die "$what is not signed as $ident"
    [ "$ents" = - ] || [ -f "$out/sign/$ents" ] || vb_die "no $ents for $what"
done
# The commit's time on every file.
python3 -I - "$out/$name.app" "$SOURCE_DATE_EPOCH" <<'P'
import os, sys
top, t = sys.argv[1], int(sys.argv[2])
for d, _, files in os.walk(top, topdown=False):
    for f in files: os.utime(os.path.join(d, f), (t, t), follow_symlinks=False)
    os.utime(d, (t, t))
P
codesign --verify --deep --strict "$out/$name.app"
step image sh "$vb_root/mac/ui-shell/dmg.sh" --local "$out/$name.app" "$out/$(printf %s "$name" | tr 'A-Z ' 'a-z-')-$VB_VERSION.$VB_BUILD-mac-arm64-local.dmg"
