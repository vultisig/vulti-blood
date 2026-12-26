#!/bin/zsh
# The probe app: a COPY of the branch's sources (HEAD of the worktree), patch_iroh.py's cuts, Probe.swift, the branch's libraries.
# build.sh WORKTREE OUT    OUT (new or this script's own) under .../mac3/iroh/
set -eu
W=${1:A}; O=${2:A}; here=${0:A:h}; B=/Users/dev/Dev/Vulti/vulti-blood/reports/handoff/mac/baseline-time
case $O in */mac3/iroh/*) ;; *) exit 2;; esac
rm -rf $O/work-app; mkdir -p $O/work-app/bindings $O/bin
git -C $W archive HEAD apple i18n bindings/swift | tar -xf - -C $O/work-app
cp -R $W/bindings/ios $O/work-app/bindings/
# TC=<archive>: another tailcat in the place of the branch's (Go's, or Blood's that reads SSL_CERT_FILE)
[ -z "${TC:-}" ] || cp $TC $O/work-app/bindings/ios/CTailcat.xcframework/macos-arm64_x86_64/libtailcat_macos.a
# RUST=<a worktree at 3f6bfc16 with its libraries>: the same probe over the Rust core, to compare with
if [ -n "${RUST:-}" ]; then rm -rf $O/work-app/bindings; mkdir -p $O/work-app/bindings/ios $O/work-app/bindings/swift
  cp -R $RUST/bindings/ios/VultiFFI.xcframework $RUST/bindings/ios/CTailcat.xcframework $RUST/bindings/ios/CVultiNet $O/work-app/bindings/ios/; cp $RUST/bindings/swift/* $O/work-app/bindings/swift/; fi
cd $O/work-app/apple && python3 $here/patch_iroh.py && cp $here/Probe.swift Shared/UI/
sed "s/macOS: \"14.0\"/macOS: \"14.4\"/; s/@NAME@/Vulti Probe5/; s/@ID@/com.vulti.baselineprobe5/; s/^        CFBundleLocalizations: .*/&\\
        NSLocalNetworkUsageDescription: Vulti talks to your phones on this network.\\
        NSBonjourServices: [_vbprobe5._tcp, _vbtesta._tcp, _vbtestb._tcp]/" $B/project.yml > project.yml
xcodegen generate --spec project.yml >/dev/null
xcodebuild -project VultiBaseline.xcodeproj -scheme VultiBaseline -configuration Release -derivedDataPath $O/dd -jobs 6 CODE_SIGNING_ALLOWED=NO ARCHS=arm64 \
  VULTI_BENCH_CONDITION=VULTI_RUST build -quiet > $O/build.log 2>&1 || { grep error: $O/build.log | sort -u | head -20; exit 1; }
b="$O/dd/Build/Products/Release/Vulti Probe5.app"; [ "$(plutil -extract CFBundleIdentifier raw "$b/Contents/Info.plist")" = com.vulti.baselineprobe5 ]
rm -rf $O/bin/A $O/bin/B; mkdir -p $O/bin/A $O/bin/B; cp -R "$b" $O/bin/A/; cp -R "$b" $O/bin/B/
plutil -replace CFBundleIdentifier -string com.vulti.baselineprobe5.second "$O/bin/B/Vulti Probe5.app/Contents/Info.plist"   # settings of its own
l=/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister
for x in "$b" $O/bin/A/*.app $O/bin/B/*.app; do $l -u "$x" 2>/dev/null || true; done
[ -x $O/bin/launch ] || swiftc -O $B/launch.swift -o $O/bin/launch
echo built
