#!/bin/sh
# Create an install image from an already signed .app. Only --notarize
# submits anything to Apple. --local is a private development artifact.
set -eu
die() { echo "dmg: $*" >&2; exit 1; }
usage="dmg.sh --local APP.app OUT-local.dmg | --notarize IDENTITY KEYCHAIN_PROFILE APP.app OUT.dmg"
case "${1:-}" in
    --local) local_only=1; shift ;;
    --notarize) [ "$#" = 5 ] || die "$usage"; local_only=0; identity=${2:?}; profile=${3:?}; shift 3 ;;
    *) die "$usage" ;;
esac
[ "$#" = 2 ] || die "$usage"
app=$1; out=$2
case "$app" in *.app) ;; *) die "$usage";; esac
case "$out" in *.dmg) ;; *) die "$usage";; esac
[ -d "$app" ] && [ ! -L "$app" ] || die "missing app"
[ ! -e "$out" ] && [ ! -L "$out" ] || die "output already exists"
codesign --verify --deep --strict "$app"
if [ "$local_only" = 1 ]; then
    case "$out" in *-local.dmg) ;; *) die "use a -local.dmg suffix";; esac
else
    signature=$(codesign -dvvv "$app" 2>&1)
    echo "$signature" | grep -q '^Authority=Developer ID Application:' || die "needs Developer ID Application"
    echo "$signature" | grep -q '^Timestamp=' || die "missing secure timestamp"
    echo "$signature" | grep -q 'flags=.*runtime' || die "needs hardened runtime"
fi
dir=$(dirname "$out")
mkdir -p "$dir"
work=$(mktemp -d "$dir/.vulti-dmg.XXXXXX")
trap 'rm -rf "$work"' EXIT
name=$(basename "$app" .app)
mkdir "$work/root"
ditto "$app" "$work/root/$name.app"
ln -s /Applications "$work/root/Applications"
codesign --verify --deep --strict "$work/root/$name.app"
image="$work/installer.dmg"
hdiutil create -quiet -volname "$name" -fs HFS+ -format UDZO -srcfolder "$work/root" "$image"
if [ "$local_only" = 0 ]; then
    codesign --timestamp --sign "$identity" "$image"
    codesign --verify --strict "$image"
    codesign -dvvv "$image" 2>&1 | grep -q '^Authority=Developer ID Application:' || die "wrong image signer"
    xcrun notarytool submit "$image" --keychain-profile "$profile" --wait
    xcrun stapler staple "$image"
    xcrun stapler validate "$image"
    spctl --assess --type open --context context:primary-signature -v "$image"
fi
hdiutil verify -quiet "$image"
mv "$image" "$out"
shasum -a 256 "$out"
