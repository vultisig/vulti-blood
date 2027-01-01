#!/bin/sh
# mac-release.sh      the Mac's RELEASE KIND on a Mac with a development certificate, from a clean checkout: release/build.sh mac, then release/mac-sign.sh.
# Nothing is installed, uploaded or notarized, and nothing is registered with Apple.
#   as it stands    the DRY RUN: "Vulti Upgrade Test" (org.vulti.blood.upgrade), by the lab's team; release/names.py, VB_DRY_RUN=yes
#   in the released app's place    **the owner's alone, on their word to this commit and to this team by name**: REPLACES_RELEASED=yes, VULTI_TEAM, VULTI_APP_NAME,
#                   VULTI_BUNDLE_ID, VULTI_HOST_NAME, VULTI_CHROME_ID and VULTI_EDGE_ID are set by whoever starts this. None has a default, and it stops at the first that is not there
#   APP_PROFILE, AUTOFILL_PROFILE, SIGN    as PROFILE, AUTOFILL_PROFILE and SIGN of mac.sh; without them those on this Mac that fit that team and id. Both are needed.
#                   Safari's extension has none, as in the released app
#   W, BLOOD_SRC, VULTI                    as in tools.sh
set -eu
die() { echo "mac-release: $*" >&2; exit 1; }
unset VB_OVER_INSTALLED VB_RELEASE VB_APP_PATCHES VB_REHEARSAL VB_GATE VB_FOR VB_REV UPGRADE_TEST VULTI_REVIEWED VULTI_SECURE_TIMESTAMP UI_REV UI_TREE VB_TRIAL VB_DRY_RUN
case ${REPLACES_RELEASED:-} in
    yes) for v in VULTI_TEAM VULTI_APP_NAME VULTI_BUNDLE_ID VULTI_HOST_NAME VULTI_CHROME_ID VULTI_EDGE_ID; do eval "[ -n \"\${$v:-}\" ]" || die "REPLACES_RELEASED=yes, and $v is not set: the owner says each by name"; done ;;
    '') unset REPLACES_RELEASED VULTI_APP_NAME VULTI_BUNDLE_ID VULTI_HOST_NAME VULTI_CHROME_ID VULTI_EDGE_ID; export VB_TRIAL=upgrade VB_DRY_RUN=yes VULTI_TEAM=243DQ8379V ;;
    *) die "REPLACES_RELEASED is $REPLACES_RELEASED: yes, or not set" ;;
esac
TOOLS_ONLY=yes; . "$(dirname "$0")/tools.sh"; die() { echo "mac-release: $*" >&2; exit 1; }
export VULTI_SRC="$VULTI"
say() { VB_KIND=release python3 -B "$root/release/names.py" --say "$1"; }
NAME=$(say NAME); ID=$(say ID); SHARED=$(say SHARED); team=$(say TEAM); old="/Applications/$NAME.app"
echo "mac-release: $NAME, $ID, team $team"
at=$W/release-$(git -C "$root" rev-parse --short=9 HEAD)-$(date +%H%M%S); mkdir "$at"
# The profiles first: without the two of them the build would be for nothing.
python3 -B "$root/scripts/test-now/profiles.py" "$team" "$ID" "$at/profiles" --group "$team.$SHARED" ${APP_PROFILE:+--app "$APP_PROFILE"} ${AUTOFILL_PROFILE:+--autofill "$AUTOFILL_PROFILE"} ${SIGN:+--sign "$SIGN"} \
    "$old/Contents/embedded.provisionprofile" "$old/Contents/PlugIns/"*.appex/Contents/embedded.provisionprofile \
    "$HOME/Library/Developer/Xcode/UserData/Provisioning Profiles" "$HOME/Library/MobileDevice/Provisioning Profiles" > "$at/profiles.txt" || { cat "$at/profiles.txt" >&2; die "a profile given by hand does not fit"; }
cat "$at/profiles.txt"; p=$at/profiles
[ -f "$p/app.provisionprofile" ] && [ -f "$p/autofill.provisionprofile" ] || die "both profiles are needed, the app's and AutoFill's (above, MISSING): nothing was built"
# The same certificate as the app that is there, where there is one: macOS and the keychain know an app by it.
sign=$(cat "$p/sign")
if [ -d "$old" ]; then
    (cd "$at" && codesign -d --extract-certificates=was "$old" 2> /dev/null) || :
    was=$([ ! -f "$at/was0" ] || shasum "$at/was0" | cut -c1-40 | tr a-f A-F); rm -f "$at"/was[0-9]
    if [ "$was" = "$sign" ]; then echo "mac-release: the certificate is the one that signed $old"; else
        echo "mac-release: NOT the certificate that signed $old (${was:-none}, and here $sign)"; [ "${REPLACES_RELEASED:-}" != yes ] || die "SIGN=<its SHA-1> and a profile that names it: in the released app's place it has to be that one"; fi
fi
sh "$root/release/build.sh" mac "$at/built"
sh "$root/release/mac-sign.sh" "$at/built" development "$sign" "$p/app.provisionprofile" "$p/autofill.provisionprofile" "$at/signed"
cat <<X

commit   $(git -C "$root" rev-parse HEAD)
built    $at/built        (signed by nobody; BUILT-WITH and SHA256SUMS beside it)
signed   $at/signed/$NAME.app
X
