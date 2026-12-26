#!/bin/sh
# ON A MAC: puts the Blood core in the place of the Rust one, and takes iroh out, in a
# checkout of vultisig/vulti at 3f6bfc16 that is for this alone (a worktree). NEVER RUN YET.
#
#   mac/swift/drop-in.sh <checkout> [arguments for mac/blood-ffi/build.sh, --clang ...]
#
# What it changes there, and nothing else:
#   bindings/swift/vulti_ffi.swift        mac/swift/DropIn's: same names, types and calls, no Rust
#   bindings/ios/VultiFFI.xcframework     made anew, macOS arm64 only, with Blood's library
#   apple/project.yml, apple/Vulti.xcodeproj/project.pbxproj     vulti-net's library and folders
#                                         are no longer linked: `canImport(CVultiNet)` is then
#                                         false, and Iroh.swift and Tailcat.swift go without
# Then build with ARCHS=arm64 (there is no Intel half) and VULTI_RUST=YES (else the Release
# app answers sites, the list and imports in Swift, and never asks Blood: apple/Rust.xcconfig).
# Needs Python 3.11 (tomllib), Xcode, and Blood: VB_BLOOD=<version> for one that is not 0.0.22.
set -eu
here=$(cd "$(dirname "$0")" && pwd); root=$(cd "$here/../.." && pwd)
to=$(cd "$1" && pwd); shift
grep -q VultiFFI.xcframework "$to/apple/project.yml" || { echo "drop-in: $to is no checkout of vulti" >&2; exit 1; }
out=$root/target/mac-arm64
"$root/mac/blood-ffi/build.sh" --target macos-arm64 -o "$out" "$@"
rm -rf "${out:?}/headers"; mkdir "$out/headers"
cp "$here/Sources/CVbMac/vb_mac.h" "$out/headers/"
printf 'module vulti_ffiFFI {\n    header "vb_mac.h"\n    export *\n}\n' > "$out/headers/module.modulemap"
mkdir -p "$to/bindings/ios"; rm -rf "${to:?}/bindings/ios/VultiFFI.xcframework"
xcodebuild -create-xcframework -library "$out/libvulti_blood.a" -headers "$out/headers" -output "$to/bindings/ios/VultiFFI.xcframework"
cp "$here/DropIn/vulti_ffi.swift" "$to/bindings/swift/vulti_ffi.swift"
perl -pi -e 's/ -lvulti_net\b//g; s{ \$\(PROJECT_DIR\)/\.\./bindings/ios/CVultiNet/[A-Za-z0-9_/-]+}{}g' "$to/apple/project.yml" "$to/apple/Vulti.xcodeproj/project.pbxproj"
echo "drop-in: done. Now: xcodebuild -project $to/apple/Vulti.xcodeproj -scheme Vulti -configuration Release ARCHS=arm64 VULTI_RUST=YES build"
