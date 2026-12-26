#!/bin/zsh
# relink.sh NEW ARCHIVE: a copy of the Blood probe with another tailcat archive
set -eu
W=/private/tmp/claude-501/s/599319929471/scratchpad/mac3/relay; cd $W; n=$1; rm -rf $n; mkdir $n; cp -cR pb/work-app $n/; cp $2 $n/work-app/bindings/ios/CTailcat.xcframework/macos-arm64_x86_64/libtailcat_macos.a
cd $n/work-app/apple; [ -z "${STAMP:-}" ] || python3 $W/stamp.py .; nice xcodebuild -project VultiBaseline.xcodeproj -scheme VultiBaseline -configuration Release -derivedDataPath $W/$n/dd -jobs 6 CODE_SIGNING_ALLOWED=NO ARCHS=arm64 VULTI_BENCH_CONDITION=VULTI_RUST build -quiet > $W/$n/build.log 2>&1 || { grep error: $W/$n/build.log | head; exit 1; }
cp -cR $W/pb/bin $W/$n/; b="$W/$n/dd/Build/Products/Release/Vulti Blood.app"; for k in A B; do cp "$b/Contents/MacOS/Vulti Blood" "$W/$n/bin/$k/Vulti Blood.app/Contents/MacOS/Vulti Blood"; done
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -u "$b" 2>/dev/null || true; echo "relinked $n"
