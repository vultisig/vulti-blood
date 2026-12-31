#!/bin/sh
# build.sh OUT      OUT/libclimb.so and climb.h, on the pinned compiler (SYMBOLS=1: with its names, for perf; BLOOD_SRC, BLOOD_STD_STORE as blood/ui_app/workspace.sh wants them)
set -eu
here=$(cd "$(dirname "$0")" && pwd); root=$(cd "$here/../../../.." && pwd); mkdir -p "$1"; o=$(cd "$1" && pwd); w=$o/ws
rm -rf "${o:?}/ws"
python3 -I "$here/../app/stage.py" "$w" app > /dev/null
cp -r "$here" "$w/checks/net/iroh/climb"; sed -i 's#"checks/net/iroh/app"\]#"checks/net/iroh/app", "checks/net/iroh/climb"]#' "$w/workspace.blood"
if [ ! -d "$w/cbor" ] && ! grep -q cbor "$w/workspace.blood"; then
    git -C "$BLOOD_SRC" archive "$(sed -n 's/^BLOOD_UI=//p' "$root/release/pins")" pkg/cbor | tar xf - -C "$w"; mv "$w/pkg/cbor" "$w/cbor"; rmdir "$w/pkg"; rm -f "$w/package.lock"
    for f in $(grep -rl 'name: "cbor"' --include=package.blood "$w/blood" "$w/checks"); do sed -i 's#name: "cbor", source: .Blood#name: "cbor"#' "$f"; done
    sed -i 's#members: \[#members: ["cbor", #' "$w/workspace.blood"
fi
cd "$w"; blood --db "$o/db" build climb --release --emit cdylib --emit-header "$o/climb.h" -o "$o/libclimb.so" ${SYMBOLS:+--symbols}
