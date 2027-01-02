#!/bin/sh
# build.sh sim|device OUT [REGISTER=yes]     the notice probe, built; installs nothing. On a Mac with Xcode and XcodeGen. `device` signs for development with the team PROBE_TEAM;
# its four ids are new to that team: REGISTER=yes, on the owner's word, lets Xcode make them and their profiles. Without it Xcode stops where one is missing.
set -eu
here=$(cd "$(dirname "$0")" && pwd); kind=${1:?sim or device}; out=${2:?a new folder}; mkdir "$out"; out=$(cd "$out" && pwd)
cp -R "$here"/Shared "$here"/Phone "$here"/Live "$here"/Watch "$here"/Face "$here"/project.yml "$out/"
# TYPES=Ask: the watch app names the activity's type in WKSupportsLiveActivityLaunchAttributeTypes; without it the list is empty, which is to mean all of them.
# WATCH_ID=watchkitapp, for simulators alone: the watch app's id ends so, as in Xcode's template, and not in "watch" as Vulti's, whose id cannot change any more.
case ${TYPES:-} in '') ;; *[!A-Za-z.,]*) echo "probe: TYPES is a list of names" >&2; exit 1 ;; *) sed -i.was "s/LaunchAttributeTypes: \[\]/LaunchAttributeTypes: [$TYPES]/" "$out/project.yml" ;; esac
case ${WATCH_ID:-watch} in watch) ;; watchkitapp) [ "$kind" = sim ] || { echo "probe: WATCH_ID is for simulators" >&2; exit 1; }; sed -i.was "s/org\.vulti\.blood\.notice\.watch/org.vulti.blood.notice.watchkitapp/" "$out/project.yml" ;; *) echo "probe: WATCH_ID is watch or watchkitapp" >&2; exit 1 ;; esac
export PROBE_TEAM=${PROBE_TEAM:-243DQ8379V}
[ "$PROBE_TEAM" != 5BP27CHH4Y ] || { echo "probe: not with the released app's team" >&2; exit 1; }
cd "$out"; xcodegen generate
case $kind in
    sim) xcodebuild -project VultiNotice.xcodeproj -scheme VultiNotice -configuration Release -destination 'generic/platform=iOS Simulator' -derivedDataPath dd build > xcodebuild.txt 2>&1 || { grep error: xcodebuild.txt | head -20 >&2; exit 1; } ;;
    device) xcodebuild -project VultiNotice.xcodeproj -scheme VultiNotice -configuration Release -destination generic/platform=iOS -derivedDataPath dd $([ "${REGISTER:-}" != yes ] || echo -allowProvisioningUpdates) build > xcodebuild.txt 2>&1 || { grep error: xcodebuild.txt | head -20 >&2; exit 1; } ;;
    *) echo "probe: sim or device" >&2; exit 1 ;;
esac
ls -d "$out"/dd/Build/Products/*/VultiNotice.app
plutil -p "$out"/dd/Build/Products/*/VultiNotice.app/Watch/NoticeWatch.app/Info.plist | grep -A3 -E 'CFBundleIdentifier|LaunchAttributeTypes'
