#!/bin/zsh
# build.sh blood|rust OUT-NAME NET-ARCHIVE [TAILCAT-ARCHIVE]: the engines' harness (no screens) with iroh linked, over Blood's core or the Rust one
# NET: the library as the app has it (public relays), or the relay-free measurement copy. VULTI_RUST off, as attempts 2 to 4 built it.
set -eu
S=/private/tmp/claude-501/s/599319929471/scratchpad/mac3/iroh; T=/Users/dev/Dev/Vulti/vulti-blood/reports/handoff/mac/baseline-time
I=/Users/dev/Dev/Vulti/worktrees/mac/first-mac-build-iroh; R=/Users/dev/Dev/Vulti/worktrees/mac/baseline; k=$1; O=$S/bench/$k; mkdir -p $O/work-harness $O/bin $O/mod
if [ ! -d $O/work-harness/apple ]; then
  cp -R ${S:h}/a4/tw/apple ${S:h}/a4/tw/i18n $O/work-harness/; mkdir -p $O/work-harness/bindings
  if [ $k = rust ]; then W=$R; else W=$I; fi
  cp -R $W/bindings/swift $O/work-harness/bindings/; cd $O/work-harness/apple; python3 $T/patch_harness.py; cp $S/bench/BaselineBench.swift Harness/
  perl -0pi -e 's/(        let config = URLSessionConfiguration\.ephemeral\n)/        if host == "127.0.0.1" { return 1 }  \/\/ measurement only: the relay on this Mac is not on port 443\n$1/' Shared/Core/Tailcat.swift
  if [ $k = rust ]; then cp $R/bindings/swift/vulti_ffiFFI.h $O/mod/; cp $R/bindings/swift/vulti_ffiFFI.modulemap $O/mod/module.modulemap
  else cp $I/bindings/ios/VultiFFI.xcframework/macos-arm64/Headers/* $O/mod/; fi
fi
cp $S/bench/BaselineBench.swift $O/work-harness/apple/Harness/; cd $O/work-harness/apple
core=$I/bindings/ios/VultiFFI.xcframework/macos-arm64/libvulti_blood.a; [ $k = rust ] && core=$(ls $R/bindings/ios/VultiFFI.xcframework/macos-arm64*/libvulti_ffi.a)
tc=${4:-$I/bindings/ios/CTailcat.xcframework/macos-arm64_x86_64/libtailcat_macos.a}
nice swiftc -O -wmo -num-threads 6 -swift-version 5 -target arm64-apple-macosx14.4 -module-name VultiHarness -I $O/mod -I $I/bindings/ios/CTailcat.xcframework/macos-arm64_x86_64/Headers \
  -I $I/bindings/ios/CVultiNet/macos/Headers $(find Shared/Core Harness -name '*.swift' | grep -v /main.swift) Harness/main.swift ../bindings/swift/vulti_ffi.swift \
  $core $tc $3 -framework Security -framework CoreFoundation -framework SystemConfiguration -framework Network -lresolv -o $O/bin/$2 > $O/$2.log 2>&1 || { grep -e error: -e uplicate -e 'ld:' $O/$2.log | sort -u | head -20; exit 1; }
grep -i -e 'ld: warn' $O/$2.log | sort -u | head; [ -x $O/bin/launch ] || swiftc -O $T/launch.swift -o $O/bin/launch; echo "$O/bin/$2"
