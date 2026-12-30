#!/bin/zsh
# only the driver changed: the same copy, built again
set -eu
O=/private/tmp/claude-501/s/599319929471/scratchpad/mac3/a4/${PR:-pr}; cp ${0:A:h}/Probe.swift $O/work-app/apple/Shared/UI/; cd $O/work-app/apple
xcodebuild -project VultiBaseline.xcodeproj -scheme VultiBaseline -configuration Release -derivedDataPath $O/dd -jobs 6 CODE_SIGNING_ALLOWED=NO ARCHS=arm64 \
  VULTI_BENCH_CONDITION=VULTI_RUST build -quiet > $O/build.log 2>&1 || { grep error: $O/build.log | sort -u | head -20; exit 1; }
b="$O/dd/Build/Products/Release/Vulti Probe4.app"
for k in A B; do cp "$b/Contents/MacOS/Vulti Probe4" "$O/bin/$k/Vulti Probe4.app/Contents/MacOS/Vulti Probe4"; done
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -u "$b" 2>/dev/null || true
echo rebuilt
