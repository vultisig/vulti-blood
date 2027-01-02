#!/bin/sh
# build.sh OUT [sim]     ON A MAC: the watch app's complication, UNSIGNED: OUT/VultiFace.appex, for arm64 and arm64_32 (sim: the simulator's arm64).
# It goes into VultiWatch.app/PlugIns before that app is signed, and is signed first, with a profile of its own: <the iPhone app's id>.watch.face.
# The names are release/names.py's for this build, the number release/version's. A project of its own, so that the released app's is left as it is. Needs Xcode and XcodeGen.
set -eu
here=$(cd "$(dirname "$0")" && pwd); root=$(cd "$here/../.." && pwd)
mkdir "$1"; out=$(cd "$1" && pwd)
say() { VB_FOR=ios python3 -B "$root/release/names.py" --say "$1"; }
FACE_ID="$(say PHONE_ID).watch.face"; . "$root/release/version"
export FACE_ID VERSION BUILD HERE="$here"
cat > "$out/project.yml" <<'Y'
name: VultiFace
options: { deploymentTarget: { watchOS: "10.4" } }
targets:
  VultiFace:
    type: app-extension
    platform: watchOS
    sources: [{ path: "${HERE}/Face.swift" }]
    settings: { base: { PRODUCT_BUNDLE_IDENTIFIER: "${FACE_ID}", MARKETING_VERSION: "${VERSION}", CURRENT_PROJECT_VERSION: "${BUILD}", SWIFT_VERSION: "5.0", SWIFT_OPTIMIZATION_LEVEL: "-Osize", SKIP_INSTALL: YES } }
    info: { path: Info.plist, properties: { CFBundleDisplayName: Vulti, CFBundleShortVersionString: $(MARKETING_VERSION), CFBundleVersion: $(CURRENT_PROJECT_VERSION), NSExtension: { NSExtensionPointIdentifier: com.apple.widgetkit-extension } } }
    scheme: {}
Y
(cd "$out" && xcodegen generate > xcodegen.txt)
if [ "${2:-}" = sim ]; then dest="generic/platform=watchOS Simulator" archs=arm64 kind=watchsimulator; else dest=generic/platform=watchOS archs="arm64 arm64_32" kind=watchos; fi
(cd "$out" && xcodebuild -project VultiFace.xcodeproj -scheme VultiFace -configuration Release -destination "$dest" -derivedDataPath dd ARCHS="$archs" ONLY_ACTIVE_ARCH=NO CODE_SIGNING_ALLOWED=NO build) > "$out/build.txt" 2>&1 \
    || { grep -E "error:|FAILED" "$out/build.txt" | head >&2; exit 1; }
cp -R "$out/dd/Build/Products/Release-$kind/VultiFace.appex" "$out/"
strip -S "$out/VultiFace.appex/VultiFace"
python3 -B "$root/apple-store/privacy.py" write "$out/VultiFace.appex"
if strings -a "$out/VultiFace.appex/VultiFace" | grep -q "^/Users/"; then echo "face: a person's folder is to be read in it" >&2; exit 1; fi
echo "face: $FACE_ID $VERSION ($BUILD), $(lipo -archs "$out/VultiFace.appex/VultiFace"), $(du -sk "$out/VultiFace.appex" | cut -f1) KB, unsigned"
