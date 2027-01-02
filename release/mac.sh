#!/bin/sh
# release/mac.sh OUT      the Mac app, signed for nobody ("-"). Called by release/build.sh mac; needs a Mac with Xcode and node, and the pinned blood on the path with
# BLOOD_SRC and BLOOD_STD_STORE (scripts/test-now/tools.sh with TOOLS_ONLY=yes makes them).
#   OUT/<name>.app    its program, the app and AutoFill's rules in one library, the two helpers, Safari's extension and AutoFill. Info.plist is final: nothing but
#                     signatures and profiles is changed after the check
#   OUT/sign/         for release/mac-sign.sh, which signs and builds nothing: the whole entitlements of each program that has any, and ORDER, what to sign and
#                     in which order
# **The app does not start as it lies here**: macOS loads the library only into a program of the same team, and "-" is no team.
# Three sets of names, one script (release/names.py):
#   Vulti Blood                   VULTI_TEAM
#   the dry run of the next       VB_TRIAL=upgrade VB_DRY_RUN=yes VULTI_TEAM: "Vulti Upgrade Test", org.vulti.blood.upgrade. Apart from names and team it differs in
#                                 one thing: it claims no setup links, which macOS would take from the app that has them
#   in the released app's place   REPLACES_RELEASED=yes VULTI_TEAM and the released names, the owner's alone; without both it stops
# What each switch is in this kind and in a test build: the table in release/README.md, "The Mac".
set -eu
here=$(cd "$(dirname "$0")" && pwd); vb_root=$(cd "$here/.." && pwd); VB_PACKAGED=yes; export VB_PACKAGED; . "$here/lib.sh"; . "$here/tools.sh"
vb_release || vb_die "release/build.sh mac starts this"
[ "$(uname -sm)" = "Darwin arm64" ] || vb_die "the Mac app is built on a Mac with Apple silicon"
for t in xcrun xcodebuild node python3; do command -v $t > /dev/null || vb_die "$t is not on the path"; done
mkdir -p "${1:?the folder for the app}"; out=$(cd "$1" && pwd); w=$out/work; rm -rf "$w"; mkdir -p "$w/src" "$out/sign"
# No file of ours may come into the checkout: a release build is of a commit.
SOURCE_DATE_EPOCH=$(vb_epoch); export PYTHONDONTWRITEBYTECODE=1 SOURCE_DATE_EPOCH
[ -n "${VULTI_TEAM:-}" ] || vb_die "VULTI_TEAM is not set (the Apple team): no build takes one by itself"
name=$(vb_name NAME) id=$(vb_name ID) team=$(vb_name TEAM)
echo "release: $name, $id, team $team, $VB_VERSION"
# What the machine brings; no pin names it yet.
{ echo "xcode=$(xcodebuild -version | tr '\n' ' ')"; echo "apple_cc=$(xcrun clang --version | head -1)"; echo "swiftc=$(xcrun swiftc --version 2> /dev/null | head -1)"; echo "sdk=$(xcrun --sdk macosx --show-sdk-version)"; echo "node=$(node --version)"; } > "$w/c-compilers"
step() { s=$(date +%s) n=$1; shift; "$@" > "$w/$n.log" 2>&1 || { tail -30 "$w/$n.log" >&2; vb_die "$n failed: $w/$n.log"; }; echo "release: $n, $(($(date +%s) - s)) s"; }
# The translators' words: the released app's, at the pinned commit.
src=$(vb_repo VULTI "$VB_PIN_VULTI_SRC"); git -C "$src" archive "$VB_PIN_VULTI_SRC" i18n/words | tar -xf - -C "$w/src"
python3 -B "$vb_root/blood/ui_app/words.py" --tables "$w/src/i18n/words" > "$w/words.log" || { cat "$w/words.log" >&2; exit 1; }   # a text with no translation stops the build
links=--links; ! vb_dry || links=
step app sh "$vb_root/mac/ext/one/build.sh" "$w/one" mac
vb_unread_off "$w/one/ws/app/core/build_kind.blood"
step names python3 "$here/names.py" --check "$w/one/ws"
step helpers sh "$vb_root/mac/ui-shell/helpers.sh" --folder "$name" "$w/helpers"
step extensions sh "$vb_root/mac/ext/plugins.sh" --browser "$vb_root/blood/ext/browser" --one "$w/one" --sign - --entitlements "$out/sign" "$w/plugins"
step bundle sh "$vb_root/mac/ui-shell/bundle.sh" --screens $links --exe "$w/one/vulti-app" --library "$w/one/libvulti_blood.dylib" --words "$w/src/i18n/words" \
    --helper "$w/helpers/vulti-mcp" --helper "$w/helpers/vulti-native-host" --plugin "$w/plugins/VultiSafari.appex" --plugin "$w/plugins/VultiAutoFill.appex" \
    --entitlements "$out/sign/VultiApp.entitlements" --sign - --out "$w/bundle"
# Nothing that the runtime takes from the environment: run outside a bundle, where the app ends by itself before it touches a file (2), and the helpers.
mkdir -p "$w/alone/MacOS" "$w/alone/Frameworks"; cp "$w/one/vulti-app" "$w/alone/MacOS/"; cp "$w/one/libvulti_blood.dylib" "$w/alone/Frameworks/"
step switches python3 "$here/switches.py" --ends 2 "$w/alone/MacOS/vulti-app"
for h in vulti-mcp vulti-native-host; do step "switches-$h" python3 "$here/switches.py" "$w/helpers/$h"; done
mv "$w/bundle/$name.app" "$out/"; app=$out/$name.app
# From the inside out, as bundle.sh signs: what, its identifier, its entitlements in sign/, which profile goes in; "." is the app itself.
{
    printf '# what\tidentifier\tentitlements\tprofile\n'
    printf '%s\t%s\t-\t-\n' Contents/Frameworks/libvulti_blood.dylib "$id.vulti-blood" Contents/MacOS/vulti-mcp org.vulti.blood.mcp Contents/MacOS/vulti-native-host org.vulti.blood.native-host
    printf 'Contents/PlugIns/VultiSafari.appex\t%s\tVultiSafari.entitlements\t-\n' "$(vb_name SAFARI)"
    printf 'Contents/PlugIns/VultiAutoFill.appex\t%s\tVultiAutoFill.entitlements\tautofill\n' "$id.autofill"
    printf '.\t%s\tVultiApp.entitlements\tapp\n' "$id"
} > "$out/sign/ORDER"
# The commit's time on every file.
python3 -I - "$app" "$SOURCE_DATE_EPOCH" <<'P'
import os, sys
top, t = sys.argv[1], int(sys.argv[2])
for d, _, files in os.walk(top, topdown=False):
    for f in files: os.utime(os.path.join(d, f), (t, t), follow_symlinks=False)
    os.utime(d, (t, t))
P
codesign --verify --deep --strict "$app"
