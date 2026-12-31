#!/bin/bash
# run.sh VN_IROH WORK [N]     packets of ours beside those of the released iroh's own code, byte for byte, on many paths, and each opened by the other. VN_IROH: ../Cargo.toml, built with --locked.
# BROKEN=1: broken copies, which have to be seen. On the pinned compiler, BLOOD_SRC as blood/ui_app/workspace.sh wants it.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd); root=$(cd "$here/../../../.." && pwd); peer=$1; mkdir -p "$2"; w=$(cd "$2" && pwd); n=${3:-6000}
python3 -I "$here/../app/stage.py" "$w/ws" app > /dev/null; mkdir -p "$w/ws/checks/net/iroh/nonce"; cp "$here"/{package,nonce}.blood "$w/ws/checks/net/iroh/nonce/"; cp "$here/door.blood" "$w/ws/blood/net/iroh/quic/door.blood"
rm -rf "$w/ws/cbor" "$w/ws/package.lock"; git -C "$BLOOD_SRC" archive "$(sed -n 's/^BLOOD_UI=//p' "$root/release/pins")" pkg/cbor | tar xf - -C "$w/ws"; mv "$w/ws/pkg/cbor" "$w/ws/cbor"; rmdir "$w/ws/pkg"
grep -rl 'name: "cbor"' --include=package.blood "$w/ws/blood" | xargs -r sed -i 's#name: "cbor", source: .Blood#name: "cbor"#'
sed -i 's#members: \[#members: ["cbor", "checks/net/iroh/nonce", #' "$w/ws/workspace.blood"
"$peer" seal "$n" > "$w/theirs"
try() { (cd "$w/ws" && blood --db "$w/db" build nonce.main --release -o "$w/nonce" > "$w/log" 2>&1) || { tail -5 "$w/log"; return 9; }; r=0; "$w/nonce" < "$w/theirs" > "$w/ours" || r=1; "$peer" open < "$w/ours" 2> /dev/null || r=1; return $r; }
try; echo "ok"
[ -z "${BROKEN:-}" ] || { f=$w/ws/blood/net/iroh/quic/protect.blood; cp "$f" "$w/keep"
    broken() { cp "$w/keep" "$f"; sed -i "$2" "$f"; ! cmp -s "$f" "$w/keep" || { echo "nothing was changed: $1"; exit 1; }; echo "-- broken: $1"; r=0; try || r=$?; [ $r = 1 ] && echo "seen" || { echo "NOT SEEN ($r)"; bad=1; }; }
    bad=0
    broken "the path is left out" 's/std.bytes.load_u32_be(iv, 0) ^ path/std.bytes.load_u32_be(iv, 0)/'
    broken "paths 0 and 1 share one" 's/std.bytes.load_u32_be(iv, 0) ^ path/std.bytes.load_u32_be(iv, 0) ^ (if path == 1 { 0 } else { path })/'
    broken "only 16 bits of the path" 's/std.bytes.load_u32_be(iv, 0) ^ path/std.bytes.load_u32_be(iv, 0) ^ (path \& 0xffff)/'
    broken "the path beside the number" 's/std.bytes.load_u64_be(iv, 4) ^ number/std.bytes.load_u64_be(iv, 4) ^ number ^ path.to_u64()/; s/std.bytes.load_u32_be(iv, 0) ^ path/std.bytes.load_u32_be(iv, 0)/'
    broken "32 bits of the number" 's/std.bytes.load_u64_be(iv, 4) ^ number/std.bytes.load_u64_be(iv, 4) ^ (number \& 0xffff_ffff)/'
    cp "$w/keep" "$f"; exit $bad; }
