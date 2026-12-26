#!/bin/zsh
# only the driver changed: the same copy, built again
set -eu
O=/private/tmp/claude-501/s/599319929471/scratchpad/mac3/a2/${PR:-pr}; cp ${0:A:h}/Probe.swift $O/work-app/apple/Shared/UI/; cd $O/work-app/apple
xcodebuild -project VultiBaseline.xcodeproj -scheme VultiBaseline -configuration Release -derivedDataPath $O/dd -jobs 6 CODE_SIGNING_ALLOWED=NO ARCHS=arm64 \
  VULTI_BENCH_CONDITION=VULTI_RUST build -quiet > $O/build.log 2>&1 || { grep error: $O/build.log | sort -u | head -20; exit 1; }
b="$O/dd/Build/Products/Release/Vulti Blood.app"
for k in A B; do cp "$b/Contents/MacOS/Vulti Blood" "$O/bin/$k/Vulti Blood.app/Contents/MacOS/Vulti Blood"; done
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -u "$b" 2>/dev/null || true
echo rebuilt
