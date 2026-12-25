#!/bin/bash
# apple.sh WORKTREE OUT on|off   scratch copy of the harness, only the file-protection write option removed
W=$1; A=$2; R=$3; D=; [ $R = on ] && D="-D VULTI_RUST"; B=/Users/dev/Dev/Vulti/vulti-new/bindings/ios; S=/private/tmp/claude-501/s/599319929471/scratchpad
mkdir -p $A/mod; cp $W/bindings/swift/vulti_ffiFFI.h $A/mod/; cp $S/importer/ap/mod/module.modulemap $A/mod/; cp $S/importer/ap/{stub.swift,unprotect.py} $A/
cd $W/apple || exit 1
f(){ find "$@" -name '*.swift'; }
t(){ n=$1 m=$2 sdk=$3 tg=$4 X=$5 N=$6; shift 6
  swiftc -typecheck $D -swift-version 5 -sdk $(xcrun --sdk $sdk --show-sdk-path) -target $tg -module-name $m -I $A/mod -I $B/CTailcat.xcframework/$X/Headers -I $B/CVultiNet/$N/Headers "$@" ../bindings/swift/vulti_ffi.swift > $A/type-$R-$n.log 2>&1
  echo "typecheck $R $n exit $?; $(grep -c error: $A/type-$R-$n.log) errors, $(grep warning: $A/type-$R-$n.log | sort -u | wc -l | tr -d ' ') warnings"; grep error: $A/type-$R-$n.log | sort -u | head -5; }
M="macosx arm64-apple-macosx14.0 macos-arm64_x86_64 macos"; I="iphonesimulator arm64-apple-ios17.0-simulator ios-arm64_x86_64-simulator ios-simulator"
if [ -z "$NOTYPE" ]; then
t Mac Vulti $M $(f Shared Mac | grep -v Shared/Extension)
t Phone Vulti $I $(f Shared Phone PhoneWatch | grep -v Shared/Extension)
t AutoFill VultiAutoFill $I $(f AutoFill Shared/Core Shared/Extension)
t Share VultiShare $I $(f ShareAction Shared/Core Shared/Extension)
t MacAutoFill VultiMacAutoFill $M $(f MacAutoFill Shared/Core)
t Watch VultiWatch watchsimulator arm64-apple-watchos10.0-simulator ios-arm64_x86_64-simulator ios-simulator $(f Watch PhoneWatch) Shared/Core/{Async,Connection,Cosigner,CosignLink,CosignWatch,Identity,TotpWire,Wire,Words}.swift
fi
H=$A/h-$R; rm -rf $H; mkdir -p $H/bindings; cp -R $W/apple $H/apple; cp -R $W/bindings/swift $H/bindings/; cp -R $W/i18n $H/i18n; cd $H || exit 1
python3 $A/unprotect.py $H
swiftc -Onone -wmo -num-threads 4 -D DEBUG $D -swift-version 5 -target arm64-apple-macosx14.0 -module-name VultiHarness -I $A/mod $(find apple/Shared/Core apple/Harness -name '*.swift' | grep -v -e /main.swift -e TailcatTest -e IrohTest) $A/stub.swift apple/Harness/main.swift bindings/swift/vulti_ffi.swift $W/target/debug/libvulti_ffi.a -framework Security -framework CoreFoundation -framework SystemConfiguration -framework Network -lresolv -o $H/harness > $A/swiftc-$R.log 2>&1; echo "harness $R build exit $?"; grep error: $A/swiftc-$R.log | head
for m in ${RUN:---sites --import --list --long-list --fitted --auto-lock --auto --health --fill --signing-root --share --key-change --add-device --emergency --agent --records --relay --items --files --locked-inbox --locked-drop --backup --behind --join-steps --two-device --one-device --rename --refresh --cosigner --codes --login-asks --decoy-retired}; do ./harness $m > $A/run-$R$m.log 2>&1; echo "harness $R $m exit $?: $(grep -c '^ok' $A/run-$R$m.log) ok; $(tail -1 $A/run-$R$m.log)"; grep -E '^FAIL' $A/run-$R$m.log | head; done
for h in NativeHost MCP; do swiftc -swift-version 5 -target arm64-apple-macosx14.0 -D DEBUG $W/apple/$h/*.swift $W/apple/Helpers/*.swift $W/apple/Shared/Core/RawJSON.swift -o $A/helper-$h > $A/helper-$h.log 2>&1; echo "helper $h exit $?"; done
./harness --helpers $A/helper-MCP $A/helper-NativeHost > $A/run-$R--helpers.log 2>&1; echo "harness $R --helpers exit $?: $(grep -c '^ok' $A/run-$R--helpers.log) ok; $(tail -1 $A/run-$R--helpers.log)"
