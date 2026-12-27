#!/bin/sh
# build-app.sh    the TEST app org.vulti.blood.crashtest, from a copy of an earlier simulator build's workspace and objects (see crash-1.md).
set -eu
here=$(cd "$(dirname "$0")" && pwd); o=$here/o; app=$here/CrashTest.app; target=arm64-apple-ios17.4-simulator
sdk=$(xcrun --sdk iphonesimulator --show-sdk-path); tc=$(dirname "$(dirname "$(xcrun -f swiftc)")")
xcrun -sdk iphonesimulator clang -target $target -std=c23 -fobjc-arc -O1 -Wall -Wextra -I"$o" -c "$here/crashhook.m" -o "$o/crashhook.o"
xcrun -sdk iphonesimulator swiftc -O -parse-as-library -target $target -module-name VBCrashTest -emit-object "$here/fatal.swift" -o "$o/fatal.o"
rm -rf "$app"; mkdir -p "$app"
(cd "$o" && xcrun -sdk iphonesimulator clang -target $target -fobjc-arc -Wl,-dead_strip BloodView.o metal_mac.o main.o drive.o crashhook.o fatal.o libapp.a \
    -L"$sdk/usr/lib/swift" -L"$tc/lib/swift/iphonesimulator" -Wl,-rpath,/usr/lib/swift \
    -framework UIKit -framework Foundation -framework Metal -framework QuartzCore -framework CoreText -framework CoreGraphics \
    -framework ImageIO -framework UniformTypeIdentifiers -framework CoreVideo -framework IOSurface -o "$app/vbct-app")
cp "$here/Info.was.plist" "$app/Info.plist"
plutil -replace CFBundleIdentifier -string org.vulti.blood.crashtest "$app/Info.plist"
plutil -replace CFBundleExecutable -string vbct-app "$app/Info.plist"
plutil -replace CFBundleDisplayName -string "Crash Test" "$app/Info.plist"
cp "$here/../marker.txt" "$app/marker.txt"
codesign --force --sign - "$app" 2>&1
ls -l "$app/vbct-app" | awk '{ print $5 " bytes" }'
