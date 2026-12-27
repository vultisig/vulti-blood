#!/bin/zsh
# build.sh OUTNAME : VultiHarness from the clone, as harness.sh of probe 2 (Rust core, no Blood; iroh linked, so no stub)
set -u
E=SCRATCH/mac3/e22; V=$E/vulti; B=$V/bindings; cd $V/apple || exit 2
swiftc -O -wmo -num-threads 6 -D DEBUG -D VULTI_RUST -swift-version 5 -target arm64-apple-macosx14.0 -module-name VultiHarness \
  -I $E/mod -I $B/ios/CTailcat.xcframework/macos-arm64_x86_64/Headers -I $B/ios/CVultiNet/macos/Headers \
  $(find Shared/Core Harness -name '*.swift' | grep -v /main.swift) Harness/main.swift ../bindings/swift/vulti_ffi.swift \
  $B/ios/VultiFFI.xcframework/macos-arm64/libvulti_ffi.a -L $B/ios/CTailcat.xcframework/macos-arm64_x86_64 -ltailcat_macos \
  -L $B/ios/CVultiNet/macos -lvulti_net -framework Security -framework CoreFoundation -framework SystemConfiguration \
  -framework Network -lresolv -o $E/bin/$1 > $E/logs/build-$1.log 2>&1
r=$?; echo "$1: swiftc exit $r, errors: $(grep -c 'error:' $E/logs/build-$1.log)"; grep 'error:' $E/logs/build-$1.log | sort -u | head -20; exit $r
