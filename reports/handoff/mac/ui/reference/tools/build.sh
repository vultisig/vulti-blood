#!/bin/zsh
# The probe app again from the a3 probe's own patched sources, with Probe.swift's added commands; offline; id org.vulti.blood.refshots
set -eu
D=SCRATCH/mac3/e12
cd $D/work-app/apple && xcodegen generate --spec project.yml >/dev/null
xcodebuild -project VultiBaseline.xcodeproj -scheme VultiBaseline -configuration Release -derivedDataPath $D/dd -jobs 6 -disableAutomaticPackageResolution CODE_SIGNING_ALLOWED=NO ARCHS=arm64 \
  VULTI_BENCH_CONDITION=VULTI_RUST build -quiet > $D/build.log 2>&1 || { grep error: $D/build.log | sort -u | head -20; exit 1; }
b="$D/dd/Build/Products/Release/Vulti Blood.app"; [ "$(plutil -extract CFBundleIdentifier raw "$b/Contents/Info.plist")" = org.vulti.blood.refshots ]
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -u "$b" 2>/dev/null || true
echo built
