#!/bin/sh
# mac.sh      "Vulti Blood" (org.vulti.blood) for this Mac, as a TEST build, from a clean checkout: the app, the two helpers, the browser extension's files.
# For made-up vaults only: no cryptographer has reviewed it. Development signing; nothing is installed, uploaded or notarized. It ends with the paths, the
# SHA-256 and the lines that install it, and writes first what is installed now (installed.txt beside the app).
#   PROFILE    a macOS development profile for org.vulti.blood; without it the one inside the installed app. With one, the app has its app group and
#              keychain group, so it finds the installed app's vault and keys; WITHOUT one it does not: it starts as a new app.
#   SIGN       the certificate's SHA-1; without it the valid "Apple Development" one of the team that the profile names
# What it needs besides: Xcode; see tools.sh for W, BLOOD_SRC, VULTI.
set -eu
. "$(dirname "$0")/tools.sh"
old="/Applications/Vulti Blood.app"
{ echo "== what is installed now, before anything is changed ($(date -u +%Y-%m-%dT%H:%MZ))"
  if [ -d "$old" ]; then
      for k in CFBundleIdentifier CFBundleShortVersionString CFBundleVersion VultiAppGroup VultiSharedKeychainGroup; do echo "$k: $(/usr/libexec/PlistBuddy -c "Print :$k" "$old/Contents/Info.plist" 2> /dev/null || echo none)"; done
      codesign -dv "$old" 2>&1 | grep -E '^(Identifier|TeamIdentifier|Authority)' || :; codesign -d --entitlements - --xml "$old" 2> /dev/null | plutil -convert xml1 -o - - 2> /dev/null || :
  else echo "no $old"; fi
  # Names, sizes and times alone; no file is opened.
  for d in "$HOME/Library/Application Support/Vulti Blood" "$HOME/Library/Group Containers/$team.org.vulti.blood.shared"; do echo "== $d"; ls -lR "$d" 2>&1 | head -60; done
} > "$out/installed.txt"
profile=${PROFILE:-}; [ -n "$profile" ] || [ ! -f "$old/Contents/embedded.provisionprofile" ] || { cp "$old/Contents/embedded.provisionprofile" "$out/profile"; profile=$out/profile; }
sign=${SIGN:-}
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
sh "$root/mac/ui-shell/app.sh" "$out/build"
sh "$root/mac/ui-shell/helpers.sh" --folder "Vulti Blood" "$out/helpers"
sh "$root/mac/ui-shell/bundle.sh" --screens --version "$VERSION" --build "$BUILD" --exe "$out/build/vulti-ui" --helper "$out/helpers/vulti-mcp" --helper "$out/helpers/vulti-native-host" \
    --words "$VULTI_WORDS" --extension "$root/blood/ext/browser" --sign "$sign" ${profile:+--profile "$profile"} --out "$out/app"
app="$out/app/Vulti Blood.app"
[ "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$app/Contents/Info.plist")" = org.vulti.blood ] || die "the bundle has another identifier"
sh "$root/mac/ui-shell/dmg.sh" --local "$app" "$out/Vulti-Blood-$VERSION-$BUILD-local.dmg"
cat <<X

commit   $(git -C "$root" rev-parse HEAD)
version  $VERSION ($BUILD)
app      $app
program  $(shasum -a 256 "$app/Contents/MacOS/vulti-blood" | cut -c1-64)
image    $out/Vulti-Blood-$VERSION-$BUILD-local.dmg
profile  ${profile:-NONE: no app group and no keychain group. An installed app's vault is NOT found; AutoFill is not there}
before   $out/installed.txt        (copy it into your RESULTS first)

To install it, once installed.txt is in the RESULTS (the old app is kept, not deleted):
  osascript -e 'quit app id "org.vulti.blood"'; sleep 3
  [ ! -d "$old" ] || mv "$old" "$out/Vulti Blood (before).app"
  ditto "$app" "$old" && open "$old"
X
