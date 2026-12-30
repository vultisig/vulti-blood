#!/bin/sh
# release/owner/mac-sign.sh OUT IDENTITY NOTARY APP.provisionprofile AUTOFILL.provisionprofile
# **The owner's step, for the owner alone. No agent and no build runs it: it signs for the public and sends the app to Apple.**
# Takes what release/build.sh mac made in OUT, builds nothing, and leaves OUT/signed/<name>.app and OUT/<name>-<version>.dmg: signed inside out with
# Developer ID and Apple's time, notarized and stapled.
#   IDENTITY   "Developer ID Application: <name> (<team>)"      NOTARY   a profile of `xcrun notarytool store-credentials`
#   the two profiles: Developer ID provisioning profiles, for the app's id and for <id>.autofill
set -eu
die() { echo "mac-sign: $*" >&2; exit 1; }
[ $# = 5 ] || die "OUT IDENTITY NOTARY APP.provisionprofile AUTOFILL.provisionprofile"
here=$(cd "$(dirname "$0")" && pwd); out=$(cd "$1" && pwd); identity=$2; notary=$3; app_profile=$4; autofill_profile=$5
case $identity in "Developer ID Application: "*) ;; *) die "the identity is not a Developer ID Application" ;; esac
[ -z "$(find "$out" -maxdepth 1 -name 'REHEARSAL-*')" ] || die "$out is a rehearsal's: it is for nobody"
[ -f "$out/sign/ORDER" ] || die "$out/sign/ORDER is not there: release/build.sh mac makes it"
set -- "$out"/*.app; [ $# = 1 ] && [ -d "$1" ] || die "one .app is to be in $out"
name=$(basename "$1" .app); plist=$1/Contents/Info.plist; get() { /usr/libexec/PlistBuddy -c "Print :$2" "$1"; }
codesign --verify --deep --strict "$1" || die "the app is not as it was built"
team=$(get "$out/sign/app.entitlements" com.apple.developer.team-identifier); id=$(get "$plist" CFBundleIdentifier)
case $identity in *"($team)") ;; *) die "the app was built for team $team, not for $identity" ;; esac
version=$(get "$plist" CFBundleShortVersionString).$(get "$plist" CFBundleVersion)
work=$(mktemp -d); trap 'rm -rf "$work"' EXIT
fits() { # PROFILE ID
    security cms -D -i "$1" > "$work/profile.plist" || die "$1 is no profile"
    has=$(get "$work/profile.plist" Entitlements:com.apple.application-identifier); [ "$has" = "$team.$2" ] || die "$1 is for $has, not $team.$2"
}
fits "$app_profile" "$id"; fits "$autofill_profile" "$id.autofill"
[ ! -e "$out/signed" ] || die "$out/signed is there already"
mkdir "$out/signed"; app="$out/signed/$name.app"; ditto "$1" "$app"
cp "$app_profile" "$app/Contents/embedded.provisionprofile"
cp "$autofill_profile" "$app/Contents/PlugIns/VultiAutoFill.appex/Contents/embedded.provisionprofile"
grep -v '^#' "$out/sign/ORDER" > "$work/order"
while IFS='	' read -r what ident ents _; do
    if [ "$ents" = - ]; then codesign --force --options runtime --timestamp --sign "$identity" --identifier "$ident" "$app/$what"
    else codesign --force --options runtime --timestamp --sign "$identity" --identifier "$ident" --entitlements "$out/sign/$ents" "$app/$what"; fi
done < "$work/order"
codesign --verify --deep --strict "$app"
sh "$here/../../mac/ui-shell/dmg.sh" --notarize "$identity" "$notary" "$app" "$out/$(printf %s "$name" | tr 'A-Z ' 'a-z-')-$version.dmg"
