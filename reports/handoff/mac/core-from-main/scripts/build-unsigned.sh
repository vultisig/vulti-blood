#!/bin/bash
# build-unsigned.sh NAME: the same, unsigned, for the size tables (attempts 3 and 4 were measured unsigned)
D=MAC3/e13; S=HOME/Dev/Vulti/worktrees/mac/first-mac-build-13
xcodebuild -project $S/apple/Vulti.xcodeproj -scheme Vulti -configuration Release -destination 'generic/platform=macOS' \
 -derivedDataPath $D/dd-un -jobs 6 -disableAutomaticPackageResolution ARCHS=arm64 ONLY_ACTIVE_ARCH=NO VULTI_RUST=YES CODE_SIGNING_ALLOWED=NO LD_GENERATE_MAP_FILE=YES build > $D/logs/app-$1.log 2>&1
echo exit $?
