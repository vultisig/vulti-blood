#!/bin/sh
# release/mac-sign.sh OUT KIND IDENTITY APP.provisionprofile AUTOFILL.provisionprofile NEW
# Signs what release/build.sh mac made in OUT and builds nothing: NEW/<name>.app, from the inside out. Run it with the environment of the build.
# It uploads nothing and notarizes nothing. OUT stays as it is.
#   KIND       development    for this Mac and the others in the profiles: IDENTITY an Apple Development certificate. NEW/…-local.dmg too
#              developer-id   **the owner's alone**: IDENTITY "Developer ID Application: <name> (<team>)", said in full. Apple's time service is asked for a stamp, and
#                             sees a digest and no file. Notarizing is another command, which the last line names
#   IDENTITY   the certificate's name or SHA-1; none is looked for
#   the two    provisioning profiles of that kind, for the app's id and for <id>.autofill
set -eu
here=$(cd "$(dirname "$0")" && pwd); vb_root=$(cd "$here/.." && pwd); VB_KIND=release; export VB_KIND; . "$here/lib.sh"
[ $# = 6 ] || { sed -n '2,11p' "$0" >&2; exit 64; }
[ "$(uname -s)" = Darwin ] || vb_die "signing needs a Mac"
out=$(cd "$1" && pwd) kind=$2 identity=$3 app_profile=$4 autofill_profile=$5 new=$6; export PYTHONDONTWRITEBYTECODE=1
name=$(vb_name NAME) id=$(vb_name ID) team=$(vb_name TEAM); built=$out/$name.app
case $kind in
    development) stamp=--timestamp=none ;;
    developer-id) stamp=--timestamp; ! vb_dry || vb_die "the dry run is for the Macs of whoever tries it: development"
        case $identity in "Developer ID Application: "*"($team)") ;; *) vb_die "developer-id: the identity is said in full, \"Developer ID Application: <name> ($team)\"" ;; esac ;;
    *) vb_die "KIND is $kind: development or developer-id" ;;
esac
[ -z "$(find "$out" -maxdepth 1 -name 'REHEARSAL-*')" ] || [ $kind = development ] || vb_die "$out is a rehearsal's: it is for nobody"
[ -d "$built" ] && [ -f "$out/sign/ORDER" ] || vb_die "$built or its sign/ORDER is not there: release/build.sh mac makes both, and this is run with the same environment"
[ ! -e "$new" ] || vb_die "$new is there already"
case $(python3 -I -c 'import os, sys; print(os.path.realpath(sys.argv[1]))' "$new")/ in /Applications/*|"$HOME/Applications/"*) vb_die "not in an Applications folder" ;; esac
python3 "$here/check.py" mac "$built" "$out/sign" > /dev/null || vb_die "the app in $out is not as it was built: python3 release/check.py mac \"$built\" \"$out/sign\""
work=$(mktemp -d); trap 'rm -rf "$work"' EXIT
fits() { # PROFILE ID
    security cms -D -i "$1" > "$work/profile.plist" || vb_die "$1 is no profile"
    python3 -I - "$work/profile.plist" "$team.$2" "$kind" <<'P' || vb_die "$1 does not fit"
import datetime, plistlib, sys
d = plistlib.load(open(sys.argv[1], "rb")); want, kind = sys.argv[2:]; why = []
has = d.get("Entitlements", {}).get("com.apple.application-identifier")
if has != want: why.append(f"it is for {has}, not {want}")
if bool(d.get("ProvisionsAllDevices")) != (kind == "developer-id"): why.append(f"it is not for {kind}")
if d["ExpirationDate"] <= datetime.datetime.now(datetime.timezone.utc).replace(tzinfo=None): why.append("it has run out")
if why: sys.exit("mac-sign: " + "; ".join(why))
P
}
fits "$app_profile" "$id"; fits "$autofill_profile" "$id.autofill"
mkdir -p "$new"; new=$(cd "$new" && pwd); app=$new/$name.app; ditto "$built" "$app"
grep -v '^#' "$out/sign/ORDER" > "$work/order"
while IFS='	' read -r what ident ents profile; do
    case $profile in app) cp "$app_profile" "$app/Contents/embedded.provisionprofile" ;; autofill) cp "$autofill_profile" "$app/$what/Contents/embedded.provisionprofile" ;; esac
    if [ "$ents" = - ]; then codesign --force --options runtime "$stamp" --sign "$identity" --identifier "$ident" "$app/$what"
    else codesign --force --options runtime "$stamp" --sign "$identity" --identifier "$ident" --entitlements "$out/sign/$ents" "$app/$what"; fi
done < "$work/order"
codesign --verify --deep --strict "$app"
codesign -dvv "$app" > "$work/said" 2>&1; case $kind in development) want="Apple Development" ;; *) want="Developer ID Application" ;; esac
grep -q "^Authority=$want: " "$work/said" || vb_die "the app is not signed by a certificate \"$want\": $(grep -m1 '^Authority=' "$work/said")"
[ $kind != developer-id ] || grep -q '^Timestamp=' "$work/said" || vb_die "the signature has no time of Apple's"
# The same look as at the built one, and now the whole entitlements, the team and the profiles.
python3 "$here/check.py" mac "$app"
image=$(printf %s "$name" | tr 'A-Z ' 'a-z-')-$VB_VERSION-mac-arm64
if [ $kind = development ]; then
    sh "$vb_root/mac/ui-shell/dmg.sh" --local "$app" "$new/$image-local.dmg"; python3 "$here/check.py" mac "$app" "$new/$image-local.dmg"
else echo "signed, not notarized: $app"; echo "the owner's next: sh mac/ui-shell/dmg.sh --notarize \"$identity\" <profile of notarytool store-credentials> \"$app\" \"$new/$image.dmg\""; fi
