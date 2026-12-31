#!/bin/sh
# The watch's Swift, compiled and run on Linux: its nine engine files as they are, the drop-in, and the Blood library,
# with a phone on UniFFI's Swift and the Rust library (linux/). Then watch/Speed.swift on both cores.
#
#   checks/watch/swift.sh <checkout of vultisig/vulti: v26.9, or 3f6bfc16> <folder of mac/blood-ffi/build.sh -o> <libvulti_ffi.a> [rounds]
#
# Needs Swift (6.4.2 was used) in PATH, and swift-crypto from github.com/apple at the first run.
# libvulti_ffi.a: `cargo build --release --locked -p vulti-ffi --lib` in the checkout. STEP=build|talk|speed runs one part.
set -eu
here=$(cd "$(dirname "$0")" && pwd); root=$(cd "$here/../.." && pwd)
app=$(cd "$1" && pwd); blood=$(cd "$2" && pwd); rust=$(cd "$(dirname "$3")" && pwd)/$(basename "$3"); rounds=${4:-20} step=${STEP:-all}
b=$root/target/watch-swift; s=$b/Sources; bin=$b/.build/release
if [ "$step" = all ] || [ "$step" = build ]; then
    mkdir -p "$b"; rm -rf "${s:?}"; cp -r "$here/linux/Sources" "$here/linux/Package.swift" "$b/"; [ ! -f "$here/linux/Package.resolved" ] || cp "$here/linux/Package.resolved" "$b/"
    mkdir -p "$s/vulti_ffiFFI" "$s/rust_ffiFFI" "$s/RustCore" "$s/SpeedBlood" "$s/SpeedRust" "$b/lib"
    for f in Async Connection Cosigner CosignLink CosignWatch Identity TotpWire Wire Words; do cp "$app/apple/Shared/Core/$f.swift" "$s/WatchTalk/"; done
    if grep -q "enum Which" "$s/WatchTalk/Cosigner.swift"; then cp "$here/linux/Marks.swift" "$s/WatchTalk/"; else cp "$here/linux/NoMarks.swift" "$s/WatchTalk/"; fi
    cp "$root/mac/swift/Sources/CVbMac/vb_mac.h" "$s/vulti_ffiFFI/"; cp "$app/bindings/swift/vulti_ffiFFI.h" "$s/rust_ffiFFI/"
    printf 'module vulti_ffiFFI {\n    header "vb_mac.h"\n    export *\n}\n' > "$s/vulti_ffiFFI/module.modulemap"
    printf 'module rust_ffiFFI {\n    header "vulti_ffiFFI.h"\n    export *\n}\n' > "$s/rust_ffiFFI/module.modulemap"
    for t in WatchTalk SpeedBlood; do cp "$root/mac/swift/DropIn/vulti_ffi.swift" "$here/linux/Compat.swift" "$s/$t/"; python3 "$root/watch/kept-facts.py" "$s/$t/vulti_ffi.swift"; done
    for t in RustCore SpeedRust; do sed 's/vulti_ffiFFI/rust_ffiFFI/g' "$app/bindings/swift/vulti_ffi.swift" > "$s/$t/vulti_ffi.swift"; done
    cp "$here/linux/Compat.swift" "$s/SpeedRust/"
    for t in SpeedBlood SpeedRust; do cp "$root/watch/Speed.swift" "$s/$t/"; done
    cp "$blood/libvulti_blood.a" "$b/lib/"; cp "$rust" "$b/lib/libvulti_ffi.a"
    # Shallow: SwiftPM would take the whole history. The commit is that of the tag 5.4.0.
    [ -d "$b/swift-crypto" ] || git -c advice.detachedHead=false clone -q --depth 1 --branch 5.4.0 https://github.com/apple/swift-crypto "$b/swift-crypto"
    [ "$(git -C "$b/swift-crypto" rev-parse HEAD)" = df01f95c89b1e93435419ed15ffd51c9d98293db ] || { echo "swift: another swift-crypto" >&2; exit 1; }
    [ -z "${ONLY_COPY:-}" ] || exit 0
    # SwiftPM does not see that a library changed: the programs are linked anew.
    for x in WatchTalk SpeedBlood SpeedRust; do rm -f "$b"/.build/release/$x; done
    (cd "$b" && swift build -c release -Xlinker -L"$b/lib" -Xlinker -lvulti_blood -Xlinker -lvulti_ffi -Xlinker -lm)
fi
if [ "$step" = all ] || [ "$step" = talk ]; then "$bin/WatchTalk" "$rounds"; fi
if [ "$step" = all ] || [ "$step" = speed ]; then
    for i in 1 2 3; do for c in Rust Blood; do "$bin/Speed$c" > "$b/$c$i.txt"; done; done
    python3 "$root/watch/speed-table.py" "$b" Rust Blood
fi
