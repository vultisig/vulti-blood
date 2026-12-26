#!/bin/sh
# The generated files here: the typed calls from mac/blood-ffi/schema, and DropIn/vulti_ffi.swift,
# which takes the place of UniFFI's file in the app. UniFFI's is read for the names, types and
# calls the app has: $VULTI_FFI_SWIFT, or the clone beside this repository.
#   generate.sh [--check]
set -eu
here=$(cd "$(dirname "$0")" && pwd); root=$(cd "$here/../.." && pwd)
new=$(mktemp -d)
cat "$root"/mac/blood-ffi/schema/*.toml > "$new/mac.toml"
"$root/bindgen/vbgen" swift "$new/mac.toml" -o "$new" --link static --rt-prefix vulti_blood --condition VULTI_BLOOD > /dev/null
put() { if [ "$check" = --check ]; then cmp "$1" "$2"; else mkdir -p "$(dirname "$2")"; cp "$1" "$2"; fi; }
check=${1:-}
for f in VbMac.swift VBRuntime.swift CVbMac/vb_mac.h CVbMac/module.modulemap; do
    case $f in *.swift) put "$new/$f" "$here/Sources/VultiBlood/$f" ;; *) put "$new/$f" "$here/Sources/$f" ;; esac
done
python3 "$here/App/check-calls.py"
python3 "$here/App/binding.py" "${VULTI_FFI_SWIFT:-$root/../vultisig/vulti/bindings/swift/vulti_ffi.swift}" > "$new/vulti_ffi.swift"
put "$new/vulti_ffi.swift" "$here/DropIn/vulti_ffi.swift"
