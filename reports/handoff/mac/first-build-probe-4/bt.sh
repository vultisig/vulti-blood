#!/bin/zsh
# bt.sh: the timing builds of attempt 3 (baseline-time/build.sh for the app, then its harness half with Blood's library and header):
#   on1, off1: VULTI_RUST on (as Vulti Blood is built) and off; both with the branch's libraries, unchanged
#   on1/bin/bench-harness-ssl, bench-harness-go: the same harness over Blood's tailcat that reads SSL_CERT_FILE, and over Go's; a relay on 127.0.0.1 is taken as answering
S=/private/tmp/claude-501/s/599319929471/scratchpad/mac3/a4; T=/Users/dev/Dev/Vulti/vulti-blood/reports/handoff/mac/baseline-time
export APP_NAME="Vulti Probe4 Time" BUNDLE_ID=com.vulti.baselinetime4
for k in off1 on1; do c=; [ $k = on1 ] && c=on
nice $T/build.sh $S/tw $S/baseline-time/$k $c > $S/bt-$k.log 2>&1; grep -e '^app:' $S/bt-$k.log   # its harness half stops: it wants the Rust library's name and iroh
O=$S/baseline-time/$k; cd $O/work-harness/apple; B=$O/work-harness/bindings; def=(); [ $k = on1 ] && def=(-D VULTI_RUST)
cp $S/IrohStub.swift Harness/
perl -0pi -e 's/(        let config = URLSessionConfiguration\.ephemeral\n)/        if host == "127.0.0.1" { return 1 }  \/\/ measurement only: the relay on this Mac is not on port 443\n$1/' Shared/Core/Tailcat.swift
one(){ nice swiftc -O -wmo -num-threads 6 $def -swift-version 5 -target arm64-apple-macosx14.4 -module-name VultiHarness -I $O/mod -I $B/ios/CTailcat.xcframework/macos-arm64_x86_64/Headers \
  $(find Shared/Core Harness -name '*.swift' | grep -v -e /main.swift -e IrohTest) Harness/main.swift ../bindings/swift/vulti_ffi.swift \
  $B/ios/VultiFFI.xcframework/macos-arm64/libvulti_blood.a $1 -framework Security -framework CoreFoundation \
  -framework SystemConfiguration -framework Network -lresolv -o $O/bin/$2 > $O/$2.log 2>&1 || { grep error: $O/$2.log | sort -u | head; return 1; }; echo "$k $2"; }
one $S/tc-blood/libtailcat.a bench-harness; one $S/tc-blood-ssl/linked.a bench-harness-ssl; one $S/keep/libtailcat_macos.go.a bench-harness-go
[ -x $O/bin/launch ] || swiftc -O $T/launch.swift -o $O/bin/launch; done; echo BT-DONE
