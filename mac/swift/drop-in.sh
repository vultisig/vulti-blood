#!/bin/sh
# ON A MAC: puts the Blood core in the place of the Rust one, and takes iroh out, in a
# checkout of vultisig/vulti at 3f6bfc16 that is for this alone (a worktree). Run on a Mac: reports/handoff/mac/first-build-attempt-2.md, -3.md;
# --keep-iroh only in part there (its link settings: iroh-back.md).
#
#   mac/swift/drop-in.sh [--keep-iroh] <checkout> [arguments for mac/blood-ffi/build.sh, --clang ...]
#
# --keep-iroh (decision 32): the Mac app and the harness link vulti-net again, with the settings of mac/iroh-shim/link.patch,
#   which is then not needed. The library first: mac/iroh-shim/build.sh <checkout> <checkout>/bindings/ios/CVultiNet/macos --target aarch64-apple-darwin
#
# What it changes there, and nothing else:
#   bindings/swift/vulti_ffi.swift        mac/swift/DropIn's: same names, types and calls, no Rust
#   bindings/ios/VultiFFI.xcframework     made anew, macOS arm64 only, with Blood's library
#   apple/project.yml, apple/Vulti.xcodeproj/project.pbxproj     vulti-net's library and folders
#                                         are no longer linked: `canImport(CVultiNet)` is then
#                                         false, and Iroh.swift and Tailcat.swift go without
#                                         and macOS 14.4 in the place of 14.0, the lowest Blood builds for
# It gives the app NO identity of its own (reports/handoff/mac/APP-IDENTITY.md: "Vulti Blood"): that is the private branch's.
# It ends by listing where the checkout still names the real app's places: such a build is NOT to be launched.
# Then build with ARCHS=arm64 (there is no Intel half) and VULTI_RUST=YES (else the Release
# app answers sites, the list and imports in Swift, and never asks Blood: apple/Rust.xcconfig).
# Needs Python 3.11 (tomllib), Xcode, and Blood: the first one in PATH, 0.0.22 or 0.0.23 (the fork: `. fork/env.sh` first).
set -eu
here=$(cd "$(dirname "$0")" && pwd); root=$(cd "$here/../.." && pwd)
iroh=; if [ "${1:-}" = --keep-iroh ]; then iroh=yes; shift; fi
to=$(cd "$1" && pwd); shift
grep -q VultiFFI.xcframework "$to/apple/project.yml" || { echo "drop-in: $to is no checkout of vulti" >&2; exit 1; }
net=$to/bindings/ios/CVultiNet/macos
[ -z "$iroh" ] || { [ -f "$net/libvulti_net.a" ] && [ -f "$net/Headers/module.modulemap" ]; } || { echo "drop-in: --keep-iroh, but no library in $net: mac/iroh-shim/build.sh first" >&2; exit 1; }
out=$root/target/mac-arm64
"$root/mac/blood-ffi/build.sh" --target macos-arm64 -o "$out" "$@"
rm -rf "${out:?}/headers"; mkdir "$out/headers"
cp "$here/Sources/CVbMac/vb_mac.h" "$out/headers/"
printf 'module vulti_ffiFFI {\n    header "vb_mac.h"\n    export *\n}\n' > "$out/headers/module.modulemap"
mkdir -p "$to/bindings/ios"; rm -rf "${to:?}/bindings/ios/VultiFFI.xcframework"
xcodebuild -create-xcframework -library "$out/libvulti_blood.a" -headers "$out/headers" -output "$to/bindings/ios/VultiFFI.xcframework"
cp "$here/DropIn/vulti_ffi.swift" "$to/bindings/swift/vulti_ffi.swift"
perl -pi -e 's/ -lvulti_net\b//g; s{ \$\(PROJECT_DIR\)/\.\./bindings/ios/CVultiNet/[A-Za-z0-9_/-]+}{}g' "$to/apple/project.yml" "$to/apple/Vulti.xcodeproj/project.pbxproj"
[ -z "$iroh" ] || perl -pi -e 's{(\$\(PROJECT_DIR\)/\.\./bindings/ios/)CTailcat\.xcframework/macos-arm64_x86_64(/Headers)?(?=["\s])}{$& $1CVultiNet/macos@{[$2 // ""]}}; s/-ltailcat_macos\b/$& -lvulti_net/' \
    "$to/apple/project.yml" "$to/apple/Vulti.xcodeproj/project.pbxproj"
perl -pi -e 's/macOS: "14\.0"/macOS: "14.4"/; s/MACOSX_DEPLOYMENT_TARGET = 14\.0;/MACOSX_DEPLOYMENT_TARGET = 14.4;/' "$to/apple/project.yml" "$to/apple/Vulti.xcodeproj/project.pbxproj"
echo "drop-in: done. To build: xcodebuild -project '$to/apple/Vulti.xcodeproj' -scheme Vulti -configuration Release -derivedDataPath <a scratch folder> ARCHS=arm64 VULTI_RUST=YES build"
# Only a help: places it does not know are not in its list. Comments are left out.
real=$(cd "$to/apple" && grep -rnE 'org\.vulti\.(app|shared|mac|mcp|native-host|otpauth)|/Users/Shared/Vulti"|appendingPathComponent\("Vulti"|NativeMessagingHosts"' \
    Shared Mac MCP NativeHost MacAutoFill SafariExtension Helpers project.yml Vulti.xcodeproj/project.pbxproj | grep -vE '^[^:]*:[0-9]+: *(//|#)' || true)
if [ -n "$real" ]; then
    echo "drop-in: DO NOT LAUNCH what is built of this. $(echo "$real" | wc -l | tr -d ' ') lines name the real app's identity or folders (APP-IDENTITY.md):"
    echo "$real" | cut -c1-160
fi
