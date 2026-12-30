#!/bin/sh
# Run the complete accessibility sweep alongside focused vault and key tests.
set -eu
root=$(cd "$(dirname "$0")/.." && pwd)
out=$(mktemp -d)
trap 'rm -rf "$out"' EXIT
export BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1 BLOOD_NO_VERDICT_CACHE=1
sh "$root/blood/ui_app/workspace.sh" "$out"
cd "$out"
blood check app
set --
for suite in phone_alert_input a11y slot_lock one_round full_disk core alone places inbox files screens d_export; do
    set -- "$@" "app/tests/${suite}_tests.blood"
done
# This case has a shorter source-level timeout, even with a global override.
picture="app.core_tests.the picture's key is hidden, found again and opens; another picture holds none"
UI_A11Y="$out/screens" blood test "$@" --timeout 600 --timeout="$picture=900"
for i in 0 1 2 3 4 5 6 7 8 9; do
    test -s "screens.$i"
done
awk '/^== / {screens++} /^FAULT / {faults++}
     END {print screens, "screens,", faults+0, "faults"; exit (screens == 0 || faults != 0)}' screens.[0-9]
