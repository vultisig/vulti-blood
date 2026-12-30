#!/bin/sh
# Run against the assembled workspace right before the device compile.
# UIKit passes a sixth value with the app group on a physical phone.
set -eu
entry="$1/app/entry_keys.blood"
if ! grep -Fq 'let group = app.places.select_home(line[0], line[5]) ?? return 0' "$entry" ||
   ! grep -Fq 'app.device_keys.Real(k.keys, k.drawn, phone_store(), phone_shared())' "$entry" ||
   grep -Fq 'move soft(folder)' "$entry" "$1/app/main.blood"; then
    echo 'Physical iPhone entry missing. Reassemble with VB_ENCLAVE=1.' >&2
    exit 1
fi
