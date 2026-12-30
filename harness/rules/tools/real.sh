#!/bin/bash
# real.sh WORKTREE OUT on|off : the harness from the worktree's own files, unmodified; run in the worktree
W=$1; A=$2; R=$3; D=; [ $R = on ] && D="-D VULTI_RUST"; I=/private/tmp/claude-501/s/599319929471/scratchpad/importer/ap
mkdir -p $A/mod; cp $W/bindings/swift/vulti_ffiFFI.h $I/mod/module.modulemap $A/mod/; cp $I/stub.swift $A/
[ -z "$(git -C $W status --short)" ] || { echo "worktree not clean"; exit 1; }
echo "$(git -C $W rev-parse HEAD), protection options in the sources: $(cat $W/apple/Shared/Core/*.swift | grep -c 'completeFileProtection')"
cd $W || exit 1
swiftc -Onone -wmo -num-threads 4 -D DEBUG $D -swift-version 5 -target arm64-apple-macosx14.0 -module-name VultiHarness -I $A/mod $(find $W/apple/Shared/Core $W/apple/Harness -name '*.swift' | grep -v -e /main.swift -e TailcatTest -e IrohTest) $A/stub.swift $W/apple/Harness/main.swift $W/bindings/swift/vulti_ffi.swift $W/target/debug/libvulti_ffi.a -framework Security -framework CoreFoundation -framework SystemConfiguration -framework Network -lresolv -o $A/harness > $A/swiftc.log 2>&1; echo "build exit $?"; grep error: $A/swiftc.log | head
for h in NativeHost MCP; do swiftc -swift-version 5 -target arm64-apple-macosx14.0 -D DEBUG $W/apple/$h/*.swift $W/apple/Helpers/*.swift $W/apple/Shared/Core/RawJSON.swift -o $A/helper-$h > $A/helper-$h.log 2>&1; echo "helper $h exit $?"; done
r(){ n=$1; shift; $A/harness "$@" > $A/run-$n.log 2>&1; echo "$n exit $?: $(grep -c '^ok' $A/run-$n.log) ok; $(tail -1 $A/run-$n.log | cut -c1-200)"; grep '^FAIL' $A/run-$n.log | head -5; }
for m in sites import list long-list fitted auto-lock auto health fill signing-root share key-change add-device emergency agent records relay items files locked-inbox locked-drop backup behind join-steps two-device one-device rename refresh cosigner codes login-asks decoy-retired; do r $m --$m; done
r helpers --helpers $A/helper-MCP $A/helper-NativeHost
for m in card-scan wifi-scan id-scan ssh net-lab; do r $m --$m; done
r whole --helper $A/helper-NativeHost --mcp-helper $A/helper-MCP
echo "worktree after: [$(git -C $W status --short)]"
