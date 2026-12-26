#!/bin/zsh
# build.sh WORKTREE OUT [on]
# The timing app and the timing harness, Release / -O, from a COPY of
# WORKTREE's apple/ with whatever libraries its bindings/ios holds.
#   on: RustCore's switch on (VULTI_RUST); the Release app has it off.
#   APP_NAME="Vulti Baseline" BUNDLE_ID=com.vulti.baselinetime   (the Blood build: "Vulti Blood", org.vulti.blood)
# Never the real app's name or id; built inside OUT only and taken out of
# Launch Services again. OUT must be new: nothing is overwritten or deleted.
# OUT gets work-app, work-harness (the patched copies) and bin/.
# Library names expected in bindings/ios are the app's own: VultiFFI.xcframework,
# CTailcat.xcframework, CVultiNet (left out when the folder is not there).
set -eu
W=${1:A}; O=${2:A}; here=${0:A:h}; cond=; [ "${3:-}" = on ] && cond=VULTI_RUST
case $O in */baseline-time*) ;; *) echo "OUT must be under a folder named baseline-time" >&2; exit 2;; esac
[ ! -e $O ] || { echo "$O exists: name a new folder" >&2; exit 2; }
name=${APP_NAME:-Vulti Baseline}; id=${BUNDLE_ID:-com.vulti.baselinetime}
[ "$name" != Vulti ] || { echo "not the real app's name" >&2; exit 2; }
case $id in org.vulti.blood|com.vulti.baseline*) ;; *) echo "bundle id: org.vulti.blood or com.vulti.baseline*" >&2; exit 2;; esac
lsr=/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister
mkdir -p $O/bin
for k in app harness; do
  mkdir -p $O/work-$k/bindings
  rsync -a --exclude build --exclude 'build-*' --exclude 'Local.xcconfig' $W/apple $O/work-$k/
  cp -R $W/bindings/ios $W/bindings/swift $O/work-$k/bindings/
  cp -R $W/i18n $O/work-$k/
done
net=(-lvulti_net); [ -d $W/bindings/ios/CVultiNet ] || net=()

cd $O/work-app/apple && python3 $here/patch_app.py
cp $here/BaselineDriver.swift Shared/UI/
sed "s/ -lvulti_net/${net:+ -lvulti_net}/" $here/project.yml | sed "s/@NAME@/$name/; s/@ID@/$id/" > project.yml
xcodegen generate --spec project.yml >/dev/null
xcodebuild -project VultiBaseline.xcodeproj -scheme VultiBaseline -configuration Release -derivedDataPath $O/work-app/build \
  -jobs 6 CODE_SIGNING_ALLOWED=NO ARCHS=arm64 VULTI_BENCH_CONDITION=$cond build -quiet > $O/app-build.log 2>&1 || { grep error: $O/app-build.log | sort -u | head -20; exit 1; }
built="$O/work-app/build/Build/Products/Release/$name.app"
[ "$(plutil -extract CFBundleIdentifier raw "$built/Contents/Info.plist")" = $id ]
cp -R "$built" $O/bin/
$lsr -u "$built" || true; $lsr -u "$O/bin/$name.app" 2>/dev/null || true
echo "$name" > $O/bin/app-name
echo "app: $O/bin/$name.app ($id)"

cd $O/work-harness/apple && python3 $here/patch_harness.py
cp $here/BaselineBench.swift Harness/
B=$O/work-harness/bindings; mkdir -p $O/mod
cp $B/swift/vulti_ffiFFI.h $O/mod/; cp $B/swift/vulti_ffiFFI.modulemap $O/mod/module.modulemap
inc=(-I $O/mod -I $B/ios/CTailcat.xcframework/macos-arm64_x86_64/Headers); lib=(-L $B/ios/CTailcat.xcframework/macos-arm64_x86_64 -ltailcat_macos)
[ -d $B/ios/CVultiNet ] && { inc+=(-I $B/ios/CVultiNet/macos/Headers); lib+=(-L $B/ios/CVultiNet/macos -lvulti_net) }
def=(); [ -n "$cond" ] && def=(-D $cond)
skip=(); [ -d $B/ios/CVultiNet ] || skip=(-e IrohTest)
swiftc -O -wmo -num-threads 6 $def -swift-version 5 -target arm64-apple-macosx14.0 -module-name VultiHarness $inc \
  $(find Shared/Core Harness -name '*.swift' | grep -v -e /main.swift $skip) Harness/main.swift ../bindings/swift/vulti_ffi.swift \
  $B/ios/VultiFFI.xcframework/macos-arm64*/libvulti_ffi.a $lib -framework Security -framework CoreFoundation -framework SystemConfiguration \
  -framework Network -lresolv -o $O/bin/bench-harness > $O/harness-build.log 2>&1 || { grep error: $O/harness-build.log | sort -u | head -20; exit 1; }
echo "harness: $O/bin/bench-harness"

swiftc -O $here/launch.swift -o $O/bin/launch
cd $here/relay && GOFLAGS=-mod=mod GOPROXY=off GOTOOLCHAIN=local GOTELEMETRY=off go build -p 6 -o $O/bin/bench-relay .
