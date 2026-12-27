#!/bin/bash
# build.sh NAME: signed/build.sh's call, without -allowProvisioningUpdates (nothing can be registered), and with a link map; own derived data
D=MAC3/e13; S=HOME/Dev/Vulti/worktrees/mac/first-mac-build-13
xcodebuild -project $S/apple/Vulti.xcodeproj -scheme Vulti -configuration Release -destination 'generic/platform=macOS' \
 -derivedDataPath $D/dd -jobs 6 -disableAutomaticPackageResolution ARCHS=arm64 ONLY_ACTIVE_ARCH=NO VULTI_RUST=YES LD_GENERATE_MAP_FILE=YES build > $D/logs/app-$1.log 2>&1
echo exit $?
