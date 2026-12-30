#!/bin/sh
# sbuild.sh COPY CONFIG
E=SCRATCH/mac3/e75
exec nice -n 19 xcodebuild -project $E/a/$1/apple/Vulti.xcodeproj -scheme VultiHarness -configuration $2 -destination 'generic/platform=macOS' -derivedDataPath $E/dd/$1 -jobs 4 -disableAutomaticPackageResolution ARCHS=arm64 ONLY_ACTIVE_ARCH=NO PRODUCT_BUNDLE_IDENTIFIER=org.vulti.blood.harness CODE_SIGN_IDENTITY=- build > $E/log/swift-$1-$2.log 2>&1
