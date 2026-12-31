#!/bin/sh
# The device keys: the one Swift file that stays (DeviceKeys.swift) as a library, and Blood over it.
#   BLOOD_SRC=<clone of vultisig/blood that has release/pins' BLOOD_UI> mac/ui-shell/keys/build.sh [--vulti CHECKOUT] [output folder]
# On a Mac: <folder>/libvulti_keys.a, <folder>/ui-keys-probe, and with --vulti (a checkout of vultisig/vulti at 3f6bfc16, which
# is only read) <folder>/vulti-real-keys, the app's own unchanged Swift for the check. Elsewhere: checks, tests, and compiles
# the Blood for macos-arm64. Installs nothing.
set -eu
here=$(cd "$(dirname "$0")" && pwd); root=$(cd "$here/../../.." && pwd); vulti= out=$root/target/ui-shell/keys
while [ $# -gt 0 ]; do
    case "$1" in --vulti) vulti=$(cd "${2:?}" && pwd); shift 2 ;; --*) echo "build: unknown option $1" >&2; exit 1 ;; *) out=$1; shift ;; esac
done
: "${BLOOD_SRC:?a clone of vultisig/blood}"
export BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1
case "$(blood --version)" in "blood 0.0.27 "*) ;; *) echo "build: needs blood 0.0.27" >&2; exit 1 ;; esac
# The C side is written twice, in the header and in Blood: the same names in both, and in the Swift.
names() { grep -oE 'vulti_keys_[a-z]+' "$1" | sort -u; }
[ "$(names "$here/vulti_keys.h")" = "$(names "$here/DeviceKeys.swift" | grep -v 'vulti_keys_h')" ] || { echo "build: the header and the Swift differ" >&2; exit 1; }
[ "$(names "$here/vulti_keys.h")" = "$(names "$root/blood/ui_keys/live.blood")" ] || { echo "build: the header and the Blood differ" >&2; exit 1; }
mkdir -p "$out"; out=$(cd "$out" && pwd); src=$(mktemp -d "$out/src.XXXXXX"); trap 'rm -rf "$src"' EXIT
git -C "$BLOOD_SRC" archive "$(sed -n 's/^BLOOD_UI=//p' "$root/release/pins")" pkg/objc | tar -xf - -C "$src"
cp -R "$root/blood/ui_shell" "$root/blood/ui_keys" "$src/"
echo 'Workspace { members: ["pkg/objc", "ui_shell", "ui_keys"] }' > "$src/workspace.blood"
# On a Mac the tests link the library too, so it comes first.
if [ "$(uname -s)" = Darwin ]; then
    sdk=$(xcrun --show-sdk-path)
    xcrun swiftc -swift-version 5 -O -parse-as-library -target arm64-apple-macos15.0 -sdk "$sdk" -module-name VultiKeys \
        -emit-library -static "$here/DeviceKeys.swift" -o "$out/libvulti_keys.a"
    mkdir -p "$src/ui_keys/vendor/lib"; cp "$out/libvulti_keys.a" "$src/ui_keys/vendor/lib/"
fi
cd "$src" && blood check ui_keys && blood test ui_keys
if [ "$(uname -s)" != Darwin ]; then
    blood build ui_keys.main --release --target macos-arm64 --emit ir -o "$src/ir"
    for f in "$src"/ir/*.ll; do clang --target=arm64-apple-macos15.0 -w -c -x ir "$f" -o "$f.o"; done
    echo "$(ls "$src"/ir/*.o | wc -l) objects for arm64 macOS; the Swift was not compiled"
    exit 0
fi
blood build ui_keys.main --release -o "$out/ui-keys-probe"
echo "built $out/ui-keys-probe"
[ -n "$vulti" ] || exit 0
core=$vulti/apple/Shared/Core
[ "$(git -C "$vulti" rev-parse HEAD:apple/Shared/Core/Identity.swift HEAD:apple/Shared/Core/DeviceKeys.swift HEAD:apple/Shared/Core/SshAgent.swift)" = "$(cat "$here/real/blobs")" ] \
    && git -C "$vulti" diff --quiet HEAD -- apple/Shared/Core || { echo "build: the checkout's key files are not those of 3f6bfc16" >&2; exit 1; }
{ printf 'import CryptoKit\nimport Foundation\nimport LocalAuthentication\nimport Security\n'
  sed -n '/^\/\/ MARK: - Device keys$/,/^\/\/ MARK: - Requests$/p' "$core/SshAgent.swift"; } > "$src/SshDeviceKeys.swift"
xcrun swiftc -swift-version 5 -O -target arm64-apple-macos15.0 -sdk "$sdk" -module-name VultiRealKeys \
    "$here/real/main.swift" "$here/real/stand-ins.swift" "$core/Identity.swift" "$core/DeviceKeys.swift" "$src/SshDeviceKeys.swift" -o "$out/vulti-real-keys"
echo "built $out/vulti-real-keys"
