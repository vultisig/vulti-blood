#!/bin/sh
# The watch's Swift, compiled and run on Linux: its nine engine files as they are, the drop-in, and the Blood library,
# with a phone on UniFFI's Swift and the Rust library (linux/). Then watch/Speed.swift on both cores.
#
#   checks/watch/swift.sh <checkout of vultisig/vulti: v26.9, or 3f6bfc16> <folder of mac/blood-ffi/build.sh -o> <libvulti_ffi.a> [rounds]
#
# Needs Swift (6.4.2 was used) in PATH, and swift-crypto from github.com/apple at the first run.
# libvulti_ffi.a: `cargo build --release --locked -p vulti-ffi --lib` in the checkout. STEP=build|talk|leaks|rough|speed runs one part.
set -eu
here=$(cd "$(dirname "$0")" && pwd); root=$(cd "$here/../.." && pwd)
app=$(cd "$1" && pwd); blood=$(cd "$2" && pwd); rust=$(cd "$(dirname "$3")" && pwd)/$(basename "$3"); rounds=${4:-20} step=${STEP:-all}
b=$root/target/watch-swift; s=$b/Sources; bin=$b/.build/release
if [ "$step" = all ] || [ "$step" = build ]; then
    mkdir -p "$b"; rm -rf "${s:?}"; cp -r "$here/linux/Sources" "$here/linux/Package.swift" "$b/"; [ ! -f "$here/linux/Package.resolved" ] || cp "$here/linux/Package.resolved" "$b/"
    mkdir -p "$s/vulti_ffiFFI" "$s/rust_ffiFFI" "$s/RustCore" "$s/SpeedBlood" "$s/SpeedRust" "$b/lib"
    for f in Async Connection Cosigner CosignLink CosignWatch Identity TotpWire Wire Words; do cp "$app/apple/Shared/Core/$f.swift" "$s/WatchTalk/"; done
    cp "$here/linux/Leaks.swift" "$here/linux/Rough.swift" "$s/WatchTalk/"
    for t in LeakBlood LeakRust; do
        mkdir -p "$s/$t"; cp "$s/LeakWatch/LeakWatch.swift" "$here/linux/Compat.swift" "$s/WatchTalk/Apple.swift" "$s/$t/"
        for f in Async Connection Cosigner CosignLink CosignWatch Identity TotpWire Wire Words; do cp "$app/apple/Shared/Core/$f.swift" "$s/$t/"; done
    done; rm -r "${s:?}/LeakWatch"
    if grep -q "enum Which" "$s/WatchTalk/Cosigner.swift"; then cp "$here/linux/Marks.swift" "$s/WatchTalk/"; else cp "$here/linux/NoMarks.swift" "$s/WatchTalk/"; fi
    cp "$root/mac/swift/Sources/CVbMac/vb_mac.h" "$s/vulti_ffiFFI/"; cp "$app/bindings/swift/vulti_ffiFFI.h" "$s/rust_ffiFFI/"
    printf 'module vulti_ffiFFI {\n    header "vb_mac.h"\n    export *\n}\n' > "$s/vulti_ffiFFI/module.modulemap"
    printf 'module rust_ffiFFI {\n    header "vulti_ffiFFI.h"\n    export *\n}\n' > "$s/rust_ffiFFI/module.modulemap"
    for t in WatchTalk SpeedBlood LeakBlood; do cp "$root/mac/swift/DropIn/vulti_ffi.swift" "$here/linux/Compat.swift" "$s/$t/"; python3 "$root/watch/kept-facts.py" "$s/$t/vulti_ffi.swift"; done
    for t in RustCore SpeedRust LeakRust; do sed 's/vulti_ffiFFI/rust_ffiFFI/g' "$app/bindings/swift/vulti_ffi.swift" > "$s/$t/vulti_ffi.swift"; done
    cp "$here/linux/Compat.swift" "$s/SpeedRust/"
    for t in SpeedBlood SpeedRust; do cp "$root/watch/Speed.swift" "$s/$t/"; done
    cp "$blood/libvulti_blood.a" "$b/lib/"; cp "$rust" "$b/lib/libvulti_ffi.a"
    # Shallow: SwiftPM would take the whole history. The commit is that of the tag 5.4.0.
    [ -d "$b/swift-crypto" ] || git -c advice.detachedHead=false clone -q --depth 1 --branch 5.4.0 https://github.com/apple/swift-crypto "$b/swift-crypto"
    [ "$(git -C "$b/swift-crypto" rev-parse HEAD)" = df01f95c89b1e93435419ed15ffd51c9d98293db ] || { echo "swift: another swift-crypto" >&2; exit 1; }
    [ -z "${ONLY_COPY:-}" ] || exit 0
    # SwiftPM does not see that a library changed: the programs are linked anew.
    for x in WatchTalk SpeedBlood SpeedRust LeakBlood LeakRust; do rm -f "$b"/.build/release/$x; done
    (cd "$b" && swift build -c release -Xlinker -L"$b/lib" -Xlinker -lvulti_blood -Xlinker -lvulti_ffi -Xlinker -lm)
fi
if [ "$step" = all ] || [ "$step" = talk ]; then "$bin/WatchTalk" "$rounds"; fi
# What the watch's process keeps, logs and stores, on each core; then with a fault of each kind, which has to be seen.
if [ "$step" = all ] || [ "$step" = leaks ]; then
    for i in 1 2 3 4 5 6 7 8 9; do for c in Rust Blood; do "$bin/WatchTalk" --leaks "$bin/Leak$c" $c > "$b/leaks-$c$i.txt"; done; done
    for f in log disk stored memory; do "$bin/WatchTalk" --leaks "$bin/LeakBlood" Blood $f > "$b/leaks-fault-$f.txt"; done
    python3 "$here/leaks.py" "$b"
fi
# Killed at any moment, and a link that loses and turns round messages.
if [ "$step" = all ] || [ "$step" = rough ]; then
    for c in Rust Blood; do "$bin/WatchTalk" --rough "$bin/Leak$c" $c "$rounds"; done
    for f in halves deaf; do if "$bin/WatchTalk" --rough "$bin/LeakBlood" Blood 3 7 $f > "$b/rough-$f.txt"; then echo "a watch with the fault '$f' passes: this check sees nothing" >&2; exit 1; else echo "fault '$f': seen, $(grep -c WRONG "$b/rough-$f.txt") wrong"; fi; done
fi
if [ "$step" = all ] || [ "$step" = speed ]; then
    for i in 1 2 3; do for c in Rust Blood; do "$bin/Speed$c" > "$b/$c$i.txt"; done; done
    python3 "$root/watch/speed-table.py" "$b" Rust Blood
fi
