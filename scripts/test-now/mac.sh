#!/bin/sh
# mac.sh      "Vulti Blood" (org.vulti.blood) for this Mac, as a TEST build, from a clean checkout: the app, the two helpers, the browser extension's files.
# For made-up vaults only: no cryptographer has reviewed it. Development signing; nothing is installed, uploaded or notarized. It ends with the paths, the
# SHA-256 and the lines that install it, and writes first what is installed now (installed.txt beside the app).
#   PROFILE, AUTOFILL_PROFILE    macOS development profiles for org.vulti.blood and org.vulti.blood.autofill; without them those on this Mac that fit (profiles.py: it
#              says what it found in installed.txt, and which is missing). With the first Safari's extension is in the app, with both AutoFill too. With the first the app has its app group and
#              keychain group, so it finds the installed app's vault and keys; WITHOUT one it does not: it starts as a new app.
#   SIGN       the certificate's SHA-1; without it the valid "Apple Development" one of the team that the profile names
#   UPGRADE_TEST=yes   "Vulti Upgrade Test" (org.vulti.blood.upgrade) instead: the rehearsal of the update from the released app, over a 26.9 of that name
#              (checks/upgrade/scratch.py; reports/upgrade/in-place-on-devices.md). It claims no setup links for 2FA codes.
#              UPGRADE_TEST=release: the same as a release build: mac-release.sh is started in this one's place.
# What it needs besides: Xcode; see tools.sh for W, BLOOD_SRC, VULTI.
set -eu
[ "${UPGRADE_TEST:-}" != release ] || exec sh "$(dirname "$0")/mac-release.sh"
. "$(dirname "$0")/tools.sh"
old="/Applications/$NAME.app" links=--links; [ "${UPGRADE_TEST:-}" != yes ] || links=
# Which app macOS gives a setup link for a 2FA code to: only asked, no link is opened and nothing is set.
ask_codes='ObjC.import("AppKit"); var u = $.NSWorkspace.sharedWorkspace.URLForApplicationToOpenURL($.NSURL.URLWithString("otpauth://totp/x")); u.isNil() ? "none" : ObjC.unwrap(u.path)'
{ echo "== what is installed now, before anything is changed ($(date -u +%Y-%m-%dT%H:%MZ))"
  if [ -d "$old" ]; then
      for k in CFBundleIdentifier CFBundleShortVersionString CFBundleVersion VultiAppGroup VultiSharedKeychainGroup; do echo "$k: $(/usr/libexec/PlistBuddy -c "Print :$k" "$old/Contents/Info.plist" 2> /dev/null || echo none)"; done
      codesign -dv "$old" 2>&1 | grep -E '^(Identifier|TeamIdentifier|Authority)' || :; codesign -d --entitlements - --xml "$old" 2> /dev/null | plutil -convert xml1 -o - - 2> /dev/null || :
  else echo "no $old"; fi
  # Names, sizes and times alone; no file is opened.
  for d in "$HOME/Library/Application Support/$NAME" "$HOME/Library/Group Containers/$team.$(say SHARED)"; do echo "== $d"; ls -lR "$d" 2>&1 | head -60; done
  echo "== setup links for 2FA codes go to: $(osascript -l JavaScript -e "$ask_codes" 2>&1)"
} > "$out/installed.txt"
# The profiles that are here already, in the installed app and where Xcode keeps them: nothing is registered or downloaded.
look() { python3 "$root/scripts/test-now/profiles.py" "$team" "$ID" "$out/profiles" --group "$team.$(say SHARED)" ${PROFILE:+--app "$PROFILE"} ${AUTOFILL_PROFILE:+--autofill "$AUTOFILL_PROFILE"} ${SIGN:+--sign "$SIGN"} \
    "$old/Contents/embedded.provisionprofile" "$old/Contents/PlugIns/VultiAutoFill.appex/Contents/embedded.provisionprofile" "$old/Contents/PlugIns/"*.appex/Contents/embedded.provisionprofile \
    "$HOME/Library/Developer/Xcode/UserData/Provisioning Profiles" "$HOME/Library/MobileDevice/Provisioning Profiles"; }
look > "$out/profiles.txt" || { cat "$out/profiles.txt" >&2; die "a profile given by hand does not fit"; }
cat "$out/profiles.txt" >> "$out/installed.txt"; cat "$out/profiles.txt"
profile= autofill= sign=${SIGN:-}
if [ -f "$out/profiles/app.provisionprofile" ]; then profile=$out/profiles/app.provisionprofile; sign=$(cat "$out/profiles/sign"); fi
[ ! -f "$out/profiles/autofill.provisionprofile" ] || autofill=$out/profiles/autofill.provisionprofile
[ -n "$sign" ] || sign=$(python3 - "$team" "$profile" <<'P'
import hashlib, plistlib, re, subprocess, sys
team, profile = sys.argv[1:]
run = lambda *a: subprocess.run(a, capture_output=True, text=True).stdout
def sha1(der): return hashlib.sha1(der).hexdigest().upper()
allowed = None
if profile: allowed = {sha1(bytes(c)) for c in plistlib.loads(subprocess.run(["security", "cms", "-D", "-i", profile], capture_output=True).stdout)["DeveloperCertificates"]}
valid = re.findall(r"\d+\) ([0-9A-F]{40}) \"(Apple Development[^\"]*)\"\s*$", run("security", "find-identity", "-v", "-p", "codesigning"), re.M)
import base64
for h, name in valid:
    if allowed is not None and h not in allowed: continue
    for pem in re.findall(r"-----BEGIN CERTIFICATE-----.*?-----END CERTIFICATE-----", run("security", "find-certificate", "-a", "-p", "-c", name), re.S):
        if sha1(base64.b64decode("".join(pem.splitlines()[1:-1]))) != h: continue
        if re.search(r"OU\s*=\s*" + team, subprocess.run(["openssl", "x509", "-noout", "-subject"], input=pem, capture_output=True, text=True).stdout): print(h); sys.exit()
P
)
[ -n "$sign" ] || die "no valid Apple Development certificate of team $team${profile:+ that the profile names}: security find-identity -v -p codesigning; then SIGN=<its SHA-1>"
sh "$root/mac/ui-shell/helpers.sh" --folder "$NAME" "$out/helpers"
bundle() { # the program, the folder, more
    exe=$1 to=$2; shift 2
    sh "$root/mac/ui-shell/bundle.sh" --screens --version "$VERSION" --build "$BUILD" --exe "$exe" --helper "$out/helpers/vulti-mcp" --helper "$out/helpers/vulti-native-host" \
        --words "$VULTI_WORDS" $links --sign "$sign" ${profile:+--profile "$profile"} --out "$to" "$@"
}
# Safari's extension reaches the app through the group's folder, which the app has with its profile alone; AutoFill has one of its own, and its rules in the app's library.
# If one of the two cannot be built, the app is made without it: the log is kept, and the last lines say so.
with=none
if [ -n "$autofill" ]; then
    if sh "$root/mac/ext/one/build.sh" "$out/one" mac > "$out/autofill.log" 2>&1 \
        && sh "$root/mac/ext/plugins.sh" --browser "$root/blood/ext/browser" --one "$out/one" --profile "$autofill" --sign "$sign" "$out/both" >> "$out/autofill.log" 2>&1 \
        && bundle "$out/one/vulti-app" "$out/app" --library "$out/one/libvulti_blood.dylib" --plugin "$out/both/VultiSafari.appex" --plugin "$out/both/VultiAutoFill.appex" >> "$out/autofill.log" 2>&1
    then with="Safari's extension and AutoFill"; else echo "test-now: NOT built with AutoFill: $out/autofill.log" >&2; tail -15 "$out/autofill.log" >&2; fi
fi
[ "$with" != none ] || sh "$root/mac/ui-shell/app.sh" "$out/build"
if [ "$with" = none ] && [ -n "$profile" ]; then
    if sh "$root/mac/ext/plugins.sh" --browser "$root/blood/ext/browser" --sign "$sign" "$out/safari" > "$out/safari.log" 2>&1 \
        && bundle "$out/build/vulti-ui" "$out/app" --plugin "$out/safari/VultiSafari.appex" >> "$out/safari.log" 2>&1
    then with="Safari's extension; NOT AutoFill"; else echo "test-now: NOT built with Safari's extension: $out/safari.log" >&2; tail -15 "$out/safari.log" >&2; fi
fi
[ "$with" != none ] || bundle "$out/build/vulti-ui" "$out/app" --extension "$root/blood/ext/browser"
app="$out/app/$NAME.app"
[ "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$app/Contents/Info.plist")" = "$ID" ] || die "the bundle has another identifier"
[ -z "$links" ] || python3 "$root/scripts/test-now/setup-codes.py" mac "$app" || die "macOS would not offer it under Set Up Codes In"
# release/capture: what the program was compiled with, and what the bundle says of it.
capture=$(python3 "$root/release/names.py" --say CAPTURE); made=$out/build/ws; [ "$with" != "Safari's extension and AutoFill" ] || made=$out/one/ws
grep -qx "pub const CAPTURE: str = \"$capture\"" "$made/app/core/own_name.blood" && [ "$(/usr/libexec/PlistBuddy -c 'Print :VultiCapture' "$app/Contents/Info.plist")" = "$capture" ] \
    || die "the app was not built as release/capture says ($capture)"
[ "$capture" = allowed ] || die "the app keeps its window out of screenshots (release/capture): a test build is for looking at together"
sh "$root/mac/ui-shell/dmg.sh" --local "$app" "$out/Vulti-Blood-$VERSION-local.dmg"
# The texts first: macOS's sh (bash 3.2) reads an apostrophe inside ${...:-...} of a here-document as the start of a quotation, and ends the script.
commit=$(git -C "$root" rev-parse HEAD); sum=$(shasum -a 256 "$app/Contents/MacOS/vulti-blood" | cut -c1-64); missing=$(grep '^MISSING: ' "$out/profiles.txt" | cut -c10- || :)
[ -n "$profile" ] || profile="NONE: no app group and no keychain group. The vault of an installed app is NOT found; AutoFill is not there"
cat <<X

commit   $commit
version  $VERSION
app      $app
program  $sum
image    $out/Vulti-Blood-$VERSION-local.dmg
profile  $profile
with     $with
screens  capture is $capture (release/capture)
missing  ${missing:-nothing}
before   $out/installed.txt        (copy it into your RESULTS first)

To install it, once installed.txt is in the RESULTS, and ONLY if no vault in the installed app is anybody's real one: this app opens the same vault and
the same keys. When that is not certain, ask the owner first. (The old app is kept, not deleted.)
  osascript -e 'quit app id "$ID"'; sleep 3
  [ ! -d "$old" ] || mv "$old" "$out/$NAME (before).app"
  ditto "$app" "$old"
macOS takes an extension from any copy of the app that it knows, so the other two are forgotten (nothing is deleted):
  R=/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister
  "\$R" -u "$out/$NAME (before).app"; "\$R" -u "$app"; "\$R" -f "$old"; open "$old"
  pluginkit -m -v -i $ID.safari; pluginkit -m -v -i $ID.autofill       (each once, in /Applications; none, if the app was made without it)
X
[ -n "$links" ] || exit 0
cat <<X
2FA codes: the app is now OFFERED under System Settings, AutoFill & Passwords, Verification Codes, Set Up Codes In; quit System Settings first, and log out
and in if it is still not in the list. It must not take the links from the app that had them ("setup links" in installed.txt). Ask again:
  osascript -l JavaScript -e '$ask_codes'
If that says another app than before, choose the one from before in that list, and write it into the RESULTS.
X
