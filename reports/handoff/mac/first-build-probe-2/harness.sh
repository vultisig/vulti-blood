#!/bin/zsh
# harness.sh: the harness half of baseline-time/build.sh for the two Blood builds, with a stub for IrohTest (iroh is not linked)
set -eu
S=/private/tmp/claude-501/s/599319929471/scratchpad/mac3/a2; T=/Users/dev/Dev/Vulti/vulti-blood/reports/handoff/mac/baseline-time
for k in off1 on1; do O=$S/baseline-time/$k; cd $O/work-harness/apple; B=$O/work-harness/bindings; def=(); [ $k = on1 ] && def=(-D VULTI_RUST)
cp $S/IrohStub.swift Harness/
swiftc -O -wmo -num-threads 6 $def -swift-version 5 -target arm64-apple-macosx14.4 -module-name VultiHarness -I $O/mod -I $B/ios/CTailcat.xcframework/macos-arm64_x86_64/Headers \
  $(find Shared/Core Harness -name '*.swift' | grep -v -e /main.swift -e IrohTest)  Harness/main.swift ../bindings/swift/vulti_ffi.swift \
  $B/ios/VultiFFI.xcframework/macos-arm64/libvulti_blood.a -L $B/ios/CTailcat.xcframework/macos-arm64_x86_64 -ltailcat_macos -framework Security -framework CoreFoundation \
  -framework SystemConfiguration -framework Network -lresolv -o $O/bin/bench-harness > $O/harness-build.log 2>&1 || { grep error: $O/harness-build.log | sort -u | head; exit 1; }
swiftc -O $T/launch.swift -o $O/bin/launch
( cd $T/relay && GOFLAGS=-mod=mod GOPROXY=off GOTOOLCHAIN=local GOTELEMETRY=off go build -p 6 -o $O/bin/bench-relay . )
echo "$k: harness built"; done
