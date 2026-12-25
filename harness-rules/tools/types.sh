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
