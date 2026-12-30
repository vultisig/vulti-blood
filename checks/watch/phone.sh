#!/bin/sh
# The phone's engine in Blood (blood/watch_phone) with the released watch app's own Swift, on Linux: the watch on UniFFI's
# Swift and the Rust library, as released, and then on the drop-in and Blood.
#
#   checks/watch/phone.sh <checkout of vultisig/vulti at v26.9> <libvulti_ffi.a> [rounds]
#
# Needs what swift.sh needs. STEP=blood|swift|run does one part. EDIT='sed script' breaks a copy of the engine first (phone-broken.sh);
# OUT: another folder for the results.
set -eu
here=$(cd "$(dirname "$0")" && pwd); root=$(cd "$here/../.." && pwd)
app=$(cd "$1" && pwd); rust=$(cd "$(dirname "$2")" && pwd)/$(basename "$2"); rounds=${3:-10} step=${STEP:-all}
b=${OUT:-$root/target/watch-phone}; s=$b/Sources; mkdir -p "$b"
if [ "$step" = all ] || [ "$step" = blood ]; then
    rm -rf "${b:?}/with"; mkdir -p "$b/with"; python3 "$here/phone/stage.py" "$b/with"
    if [ -n "${EDIT:-}" ]; then
        cp "$b/with/wrist_wrist.blood" "$b/before"; sed "$EDIT" "$b/before" > "$b/with/wrist_wrist.blood"
        ! cmp -s "$b/before" "$b/with/wrist_wrist.blood" || { echo "phone: the edit changed nothing" >&2; exit 2; }
    fi
    "$root/mac/blood-ffi/build.sh" --with "$b/with" -o "$b/lib" > "$b/blood.log" 2>&1 || { tail -20 "$b/blood.log"; exit 2; }
    tail -1 "$b/blood.log"
fi
if [ "$step" = all ] || [ "$step" = swift ]; then
    rm -rf "${s:?}"; mkdir -p "$s/vulti_ffiFFI" "$s/rust_ffiFFI" "$s/WristRust" "$s/WristBlood"
    cp "$here/phone/Package.swift" "$b/"
    for m in CryptoKit Network Security os; do cp -r "$here/linux/Sources/$m" "$s/"; done
    cp -r "$here/phone/Sources/BloodPhone" "$s/"
    python3 - "$root/mac/swift/Sources/CVbMac/vb_mac.h" "$b/lib/vb_mac.h" > "$s/vulti_ffiFFI/vb_mac.h" <<'PY'
# The Mac's header, which has the runtime's functions too, and the test's three.
import re, sys
print(open(sys.argv[1]).read()); print("\n".join(re.findall(r"^int32_t vb_mac_test_wrist\w*\([^;]*;", open(sys.argv[2]).read(), re.M)))
PY
    cp "$app/bindings/swift/vulti_ffiFFI.h" "$s/rust_ffiFFI/"
    printf 'module vulti_ffiFFI {\n    header "vb_mac.h"\n    export *\n}\n' > "$s/vulti_ffiFFI/module.modulemap"
    printf 'module rust_ffiFFI {\n    header "vulti_ffiFFI.h"\n    export *\n}\n' > "$s/rust_ffiFFI/module.modulemap"
    for t in BloodPhone WristBlood; do cp "$root/mac/swift/DropIn/vulti_ffi.swift" "$s/$t/"; done
    sed 's/vulti_ffiFFI/rust_ffiFFI/g' "$app/bindings/swift/vulti_ffi.swift" > "$s/WristRust/vulti_ffi.swift"
    for t in BloodPhone WristBlood WristRust; do cp "$here/linux/Compat.swift" "$s/$t/"; done
    for t in WristBlood WristRust; do
        for f in Async Connection Cosigner CosignLink CosignWatch Identity TotpWire Wire Words; do cp "$app/apple/Shared/Core/$f.swift" "$s/$t/"; done
        cp "$here"/linux/Sources/WatchTalk/Apple.swift "$here"/phone/Sources/Wrist/*.swift "$s/$t/"
        python3 "$here/phone/cut.py" "$app/apple/Shared/Core/CosignOwner.swift" > "$s/$t/Cut.swift"
        # The only change to a file of the app: each message the watch opens is noted.
        sed -i 's/^                        mailbox.push(inner)$/                        Heard.note(inner); mailbox.push(inner)/' "$s/$t/Connection.swift"
        [ "$(grep -c 'Heard.note' "$s/$t/Connection.swift")" = 1 ] || { echo "phone: Connection.swift has changed" >&2; exit 1; }
    done
    [ -d "$b/swift-crypto" ] || git -c advice.detachedHead=false clone -q --depth 1 --branch 5.4.0 https://github.com/apple/swift-crypto "$b/swift-crypto"
    [ "$(git -C "$b/swift-crypto" rev-parse HEAD)" = df01f95c89b1e93435419ed15ffd51c9d98293db ] || { echo "phone: another swift-crypto" >&2; exit 1; }
    cp "$rust" "$b/lib/libvulti_ffi.a"
    # SwiftPM does not see that a library changed: the programs are linked anew.
    rm -f "$b"/.build/release/WristRust "$b"/.build/release/WristBlood
    (cd "$b" && swift build -c release ${ONLY:+--product "$ONLY"} -Xlinker -L"$b/lib" -Xlinker -lvulti_blood -Xlinker -lvulti_ffi -Xlinker -lm > "$b/swift.log" 2>&1) || { grep -aE "^/.*error" "$b/swift.log" | cut -c1-300 | sort -u | head -30; exit 2; }
fi
if [ "$step" = all ] || [ "$step" = run ]; then
    bad=0
    for c in Rust Blood; do echo "the watch on $c:"; timeout "${LIMIT:-300}" "$b/.build/release/Wrist$c" "$rounds" || bad=1; done
    exit $bad
fi
