#!/bin/sh
xcodebuild -project /Users/dev/Dev/Vulti/worktrees/mac/first-mac-build-iroh/apple/Vulti.xcodeproj -scheme Vulti -configuration Release -destination 'generic/platform=macOS' -derivedDataPath /private/tmp/claude-501/s/599319929471/scratchpad/mac3/iroh/dd -jobs 6 -disableAutomaticPackageResolution ARCHS=arm64 ONLY_ACTIVE_ARCH=NO VULTI_RUST=YES CODE_SIGNING_ALLOWED=NO LD_GENERATE_MAP_FILE=YES build > $1 2>&1
echo "exit $?"; grep -E 'error:' $1 | sort -u > $1.err; wc -l < $1.err
