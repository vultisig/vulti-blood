#!/bin/sh
# The generated files here, from mac/blood-ffi/schema and, for App/BloodBridge.swift,
# the core's vulti_ffi.swift ($VULTI_FFI_SWIFT, or the clone beside this repository).
#   generate.sh [--check]
set -eu
here=$(cd "$(dirname "$0")" && pwd); root=$(cd "$here/../.." && pwd)
new=$(mktemp -d)
cat "$root"/mac/blood-ffi/schema/*.toml > "$new/mac.toml"
"$root/bindgen/vbgen" swift "$new/mac.toml" -o "$new" --link static --rt-prefix vulti_blood --condition VULTI_BLOOD > /dev/null
for f in VbMac.swift VBRuntime.swift CVbMac/vb_mac.h CVbMac/module.modulemap; do
    case $f in *.swift) to=$here/Sources/VultiBlood/$f ;; *) to=$here/Sources/$f ;; esac
    if [ "${1:-}" = --check ]; then cmp "$new/$f" "$to"; else cp "$new/$f" "$to"; fi
done
ffi=${VULTI_FFI_SWIFT:-$root/../vultisig/vulti/bindings/swift/vulti_ffi.swift}
python3 "$here/App/bridge.py" "$ffi" > "$new/BloodBridge.swift"
if [ "${1:-}" = --check ]; then cmp "$new/BloodBridge.swift" "$here/App/BloodBridge.swift"; else cp "$new/BloodBridge.swift" "$here/App/BloodBridge.swift"; fi
