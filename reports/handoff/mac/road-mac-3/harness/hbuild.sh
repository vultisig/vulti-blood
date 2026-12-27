#!/bin/sh
# hbuild.sh CONFIG : the harness of the patched scratch copy
exec nice -n 19 xcodebuild -project SCRATCH/mac3/e82/app/apple/Vulti.xcodeproj -scheme VultiHarness -configuration $1 -destination 'generic/platform=macOS' -derivedDataPath SCRATCH/mac3/e82/dd -jobs 4 -disableAutomaticPackageResolution ARCHS=arm64 ONLY_ACTIVE_ARCH=NO PRODUCT_BUNDLE_IDENTIFIER=org.vulti.blood.harness CODE_SIGN_IDENTITY=- build
