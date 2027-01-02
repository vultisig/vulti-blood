#!/bin/sh
# iphone-release.sh      our iPhone app with 26.9's own watch app inside, for both kinds of watch (arm64_32 and arm64), built and signed from a clean checkout.
# Nothing is installed, launched, uploaded or registered. For reports/watch/upgrade.md; no cryptographer has reviewed the core.
#   as it stands    the REHEARSAL: "Vulti Upgrade Test", org.vulti.blood.upgrade and .watch, by the lab's team
#   in the released app's place    **the owner's alone, on their word to this commit and to this team by name**: REPLACES_RELEASED=yes, VULTI_TEAM, VULTI_APP_NAME,
#                   VULTI_BUNDLE_ID, VULTI_HOST_NAME, VULTI_CHROME_ID and VULTI_EDGE_ID are set by whoever starts this. None has a default, and it stops at the first that is not there
#   PROGRAM         the commit whose app this is. Needed: what differs from it may be build scripts, checks and reports alone
#   OLD             26.9 as it was built and signed (an .app), only read: the same ids, team, groups and rights, and a lower number. Needed in the released app's place;
#                   a rehearsal without it is told so
#   WATCH_KIT, WATCH_KIT_SHA256    a VultiFFI.xcframework that was made from v26.9 by its scripts/build-ios.sh, and its sum as this prints it; else it is made once and kept in $W
#   W, BLOOD_SRC, VULTI    as in tools.sh
# Profiles: those on this Mac. It never lets Xcode make one: where one of the four is missing it stops, before the long part.
# What it needs besides: Xcode with the iOS and watchOS SDKs, XcodeGen, rustup with the component rust-src (the older watches' core is built with its std).
set -eu
die() { echo "iphone-release: $*" >&2; exit 1; }
unset VB_OVER_INSTALLED VB_RELEASE VB_APP_PATCHES VB_REHEARSAL VB_GATE VB_REV VB_DRY_RUN VB_TRIAL UPGRADE_TEST VULTI_REVIEWED UI_REV UI_TREE VB_APP_ID VB_TEAM VB_WATCH_ARCHS VB_WATCH_FLOOR VB_LOOKS VB_DEBUG SIGN PROFILES
case ${REPLACES_RELEASED:-} in
    yes) for v in VULTI_TEAM VULTI_APP_NAME VULTI_BUNDLE_ID VULTI_HOST_NAME VULTI_CHROME_ID VULTI_EDGE_ID; do eval "[ -n \"\${$v:-}\" ]" || die "REPLACES_RELEASED=yes, and $v is not set: the owner says each by name"; done; export REPLACES_RELEASED; kind=release trial=; [ -n "${OLD:-}" ] || die "OLD is not set: in the released app's place it is held against the 26.9 that was signed before" ;;
    '') unset REPLACES_RELEASED VULTI_TEAM VULTI_APP_NAME VULTI_BUNDLE_ID VULTI_HOST_NAME VULTI_CHROME_ID VULTI_EDGE_ID; kind=test trial=upgrade ;;
    *) die "REPLACES_RELEASED is $REPLACES_RELEASED: yes, or not set" ;;
esac
[ -z "${OLD:-}" ] || [ -d "$OLD" ] || die "OLD: no app at $OLD"
[ -z "${WATCH_KIT:-}" ] || [ -n "${WATCH_KIT_SHA256:-}" ] || die "WATCH_KIT is a core from outside: WATCH_KIT_SHA256 has to say which"
TAG=fd40ba83ed9e228facafff53b1f6b2c90b1c0f21     # v26.9 of the released app
TOOLS_ONLY=yes; . "$(dirname "$0")/tools.sh"; die() { echo "iphone-release: $*" >&2; exit 1; }
export VB_KIND=$kind VB_FOR=ios; [ -z "$trial" ] || export VB_TRIAL=$trial
for t in xcodegen codesign lipo security; do command -v $t > /dev/null || die "$t is not on the PATH"; done
# The program is the one that was tried: nothing that goes into it is another.
: "${PROGRAM:?iphone-release: PROGRAM=the commit whose app this is}"
git -C "$root" cat-file -e "$PROGRAM^{commit}" 2> /dev/null || die "PROGRAM=$PROGRAM is no commit here"
other=$(git -C "$root" diff --name-only "$PROGRAM" HEAD | grep -vE '^(reports|checks|watch|scripts)/|^release/(check|watchos)\.py$|^release/forbidden\.tsv$|^ios/lab/(project\.sh|check\.sh|watch[a-z-]*\.(py|yml))$|^ios/(ext|ui_shell)/build\.sh$|^ios/ui_shell/watch/embed\.py$' || :)
[ -z "$other" ] || die "this is not the app of $PROGRAM; changed since: $(echo "$other" | head -5 | tr '\n' ' ')"
say() { python3 -B "$root/release/names.py" --say "$1"; }
NAME=$(say NAME); ID=$(say PHONE_ID); team=$(say TEAM); . "$root/release/version"
echo "iphone-release: $NAME $VERSION ($BUILD), $ID and $ID.watch, team $team"
at=$W/iphone-$(git -C "$root" rev-parse --short=9 HEAD)-$(date +%H%M%S); mkdir "$at"
python3 -B "$root/ios/lab/watch-signed.py" profiles > "$at/profiles.txt" || { cat "$at/profiles.txt" >&2; die "nothing was built"; }
cat "$at/profiles.txt"
git -C "$VULTI" cat-file -e "$TAG^{commit}" 2> /dev/null || git -C "$VULTI" fetch -q origin tag v26.9
clone=$VULTI
kit_sum() { (cd "$1" && find . -type f | LC_ALL=C sort | while read -r f; do shasum -a 256 "$f"; done) | shasum -a 256 | cut -c1-64; }
# ---- the core of 26.9's watch app, from its tag: for both kinds of watch, or not at all. The same for every set of names.
kit=${WATCH_KIT:-$W/watch-core-26.9-mapped/bindings/ios/VultiFFI.xcframework}
if [ -z "${WATCH_KIT:-}" ] && [ ! -d "$kit" ]; then
    [ ! -f "$HOME/.cargo/env" ] || . "$HOME/.cargo/env"
    command -v rustup > /dev/null || die "rustup is not on the PATH"
    [ -d "$(rustc --print sysroot)/lib/rustlib/src/rust/library/std" ] || die "rust-src is not installed (rustup component add rust-src): without it there is no app for Series 6 to 8, SE 2 and Ultra"
    rm -rf "${W:?}/watch-core-26.9-mapped"; git clone -q --no-checkout "$clone" "$W/watch-core-26.9-mapped"; git -C "$W/watch-core-26.9-mapped" checkout -q --detach $TAG
    echo "iphone-release: 26.9's core, once: some minutes, $W/watch-core.txt"
    # No person's folder is to be read in it: where the sources lay gets a neutral name. Of two that fit the later one counts.
    (cd "$W/watch-core-26.9-mapped" && s=$(printf '\037') && export CARGO_ENCODED_RUSTFLAGS="--remap-path-prefix=$HOME=/build/own$s--remap-path-prefix=$PWD=/build/vulti$s--remap-path-prefix=$(pwd -P)=/build/vulti$s--remap-path-prefix=${CARGO_HOME:-$HOME/.cargo}=/build/cargo$s--remap-path-prefix=${RUSTUP_HOME:-$HOME/.rustup}=/build/rustup$s--remap-path-prefix=$(rustc --print sysroot)/lib/rustlib/src/rust=/build/rust" \
        && sh scripts/build-ios.sh) > "$W/watch-core.txt" 2>&1 || { tail -20 "$W/watch-core.txt" >&2; rm -rf "$kit"; die "26.9's core was not built"; }
    rustc --version > "$W/watch-core.rustc"; kit_sum "$kit" > "$W/watch-core.sha256"
fi
# The core holds the watch's share: it is the one that was made here, or the one that was named, byte for byte.
want=${WATCH_KIT_SHA256:-$([ -n "${WATCH_KIT:-}" ] || cat "$W/watch-core.sha256" 2> /dev/null || :)}; is=$(kit_sum "$kit")
[ -n "$want" ] && [ "$is" = "$want" ] || die "the watch's core $kit is $is, not ${want:-known: take $W/watch-core-26.9-mapped away and it is made again}"
# ---- 26.9's watch app, with this build's names, version and number, and nothing else changed
git clone -q --no-checkout "$clone" "$at/watch"; git -C "$at/watch" checkout -q --detach $TAG
python3 -B "$root/watch/project.py" "$at/watch" --rust
python3 -B "$root/watch/notice/put.py" "$at/watch"
[ -z "$(git -C "$at/watch" status --porcelain | grep -vE '^ M (apple|i18n/words)/' || :)" ] || die "more than apple/ and the words was changed in the released sources"
mkdir -p "$at/watch/bindings/ios"; cp -R "$kit" "$at/watch/bindings/ios/VultiFFI.xcframework"
# ---- the iPhone app around it. The words and the texts of the extensions are read out of the tag.
mkdir "$at/words"; git -C "$clone" archive $TAG i18n/words apple | tar -xf - -C "$at/words"; export VULTI="$at/words" VULTI_WORDS="$at/words/i18n/words"
VB_WATCH_CORE=released VULTI_WATCH="$at/watch" sh "$root/ios/lab/project.sh" "$at/lab"
(cd "$at/lab/xcode" && xcodebuild -project VultiBlood.xcodeproj -scheme VultiBlood -configuration Release -destination generic/platform=iOS -derivedDataPath "$at/dd" DEVELOPMENT_TEAM="$team" build) > "$at/xcodebuild.txt" 2>&1 \
    || { grep -E "error|FAILED" "$at/xcodebuild.txt" | head -30 >&2; die "Xcode did not build or sign it: $at/xcodebuild.txt"; }
app=$at/dd/Build/Products/Release-iphoneos/VultiBlood.app; [ -d "$app" ] || die "no app at $app"
# ---- is it what it should be?
archs=$(lipo -archs "$app"/Watch/*.app/VultiWatch) || die "no watch app in it"
for a in arm64 arm64_32; do case " $archs " in *" $a "*) ;; *) die "NOT TO BE INSTALLED: its watch app is for $archs, and not for $a" ;; esac; done
codesign --verify --deep --strict "$app" || die "the signature does not hold"
python3 -B "$root/ios/lab/watch-signed.py" app "$app" ${OLD:+--old "$OLD"} || die "NOT TO BE INSTALLED: $app"
# What 26.9's watch app was written by others is said in the iPhone's app: the released app's own list, as it is at the tag.
git -C "$clone" show "$TAG:site/licences.txt" | cmp -s - "$app/licences-watch.txt" || die "NOT TO BE INSTALLED: the iPhone app has no list of whose work is in the watch app"
[ "$kind" != release ] || python3 -B "$root/checks/iphone_icon.py" app "$app" || die "NOT TO BE INSTALLED: under the released name it has not the released icon"
# The watch app's own: id, companion, name, version, both processors, 26.9's core alone, the one key service. On a copy without its signature: a development one names a team and a debugger.
mkdir "$at/look"; cp -R "$app"/Watch/*.app "$at/look/"; for w in "$at"/look/*.app; do codesign --remove-signature "$w"; rm -rf "$w/embedded.mobileprovision" "$w/_CodeSignature"; done
python3 -B "$root/release/check.py" watch-released "$at/look" || die "NOT TO BE INSTALLED: its watch app is not as it should be"
python3 -B "$root/scripts/test-now/setup-codes.py" iphone "$app" || die "iOS would not offer it for setting up 2FA codes"
python3 -B "$root/apple-store/privacy.py" check "$app"
python3 -B "$root/ios/lab/stripped.py" "$app" || die "NOT TO BE INSTALLED: the app was not linked as ios/link-flags says"
cat <<Y

commit   $(git -C "$root" rev-parse HEAD), the app of $(git -C "$root" rev-parse "$PROGRAM")
version  $VERSION ($BUILD)
app      $app
program  $(shasum -a 256 "$app/VultiBlood" | cut -c1-64)
watch    $(shasum -a 256 "$app"/Watch/*.app/VultiWatch | cut -c1-64) ($(lipo -archs "$app"/Watch/*.app/VultiWatch))
core     $is ($([ -n "${WATCH_KIT:-}" ] && echo "given" || cat "$W/watch-core.rustc"))
NOTHING IS INSTALLED, and this prints no line that does it.
Y
