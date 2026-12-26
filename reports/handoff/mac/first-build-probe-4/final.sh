#!/bin/zsh
# final.sh: attempt 4 finished: the same core (dfb1102a), the tailcat of main ec530d78 (4f2d0dea); app, sizes, probes, harness
S=/private/tmp/claude-501/s/599319929471/scratchpad/mac3/a4; A2=/Users/dev/Dev/Vulti/worktrees/mac/first-mac-build-a2; T=/Users/dev/Dev/Vulti/vulti-blood/reports/handoff/mac/baseline-time; F=$S/../relay/fix; cd $S
L=/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister
slice=$A2/bindings/ios/CTailcat.xcframework/macos-arm64_x86_64/libtailcat_macos.a
[ -f keep/old/libtailcat-e790.a ] || cp -p $slice keep/old/libtailcat-e790.a
cp $F/rel/libtailcat.a $slice; shasum -a 256 $slice
cp $F/tst/libtailcat.a tc-new/linked.a; ar rs tc-new/linked.a $F/tst/allow-test-roots.o 2>/dev/null; shasum -a 256 tc-new/linked.a
time ./build-app.sh $S/b2.log; $L -u "$S/dd/Build/Products/Release/Vulti Blood.app"
shasum -a 256 "$S/dd/Build/Products/Release/Vulti Blood.app/Contents/MacOS/Vulti Blood"
../a2/sizes.sh $S/dd/Build/Products/Release $S/sz2 > sizes2.txt; cat sizes2.txt
python3 $T/../baseline-linkmap.py "$S/dd/Build/Intermediates.noindex/Vulti.build/Release/Vulti.build/Vulti Blood-LinkMap-normal-arm64.txt" > linkmap2.txt; cat linkmap2.txt | head -20
mkdir -p keep/old/bins; for p in pr prl; do [ -d keep/old/bins/$p ] || cp -cR $p/bin keep/old/bins/$p; done
$S/probe/build.sh $A2 $S/pr; echo pr $?
TC=$S/tc-new/linked.a $S/probe/build.sh $A2 $S/prl; echo prl $?
O=$S/baseline-time/off1; cd $O/work-harness/apple; B=$O/work-harness/bindings
nice swiftc -O -wmo -num-threads 6 -swift-version 5 -target arm64-apple-macosx14.4 -module-name VultiHarness -I $O/mod -I $B/ios/CTailcat.xcframework/macos-arm64_x86_64/Headers \
  $(find Shared/Core Harness -name '*.swift' | grep -v -e /main.swift -e IrohTest) Harness/main.swift ../bindings/swift/vulti_ffi.swift \
  $B/ios/VultiFFI.xcframework/macos-arm64/libvulti_blood.a $S/tc-new/linked.a -framework Security -framework CoreFoundation \
  -framework SystemConfiguration -framework Network -lresolv -o $O/bin/bench-harness-ssl2 > $O/ssl2.log 2>&1; echo harness $?; shasum -a 256 $O/bin/bench-harness-ssl2
echo FINAL-DONE
