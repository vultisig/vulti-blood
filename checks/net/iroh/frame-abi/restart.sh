#!/bin/bash
# Test only. Use a completed frame-abi/build.sh --consumer directory.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$here/../../../.." && pwd)
out=$(cd "${1:?provide consumer output directory}" && pwd)
mode=${2:-debug}
opts=()
case "$mode" in release) opts=(--release);; debug) ;; *) exit 2;; esac
test -s "$out/frame_probe.wasm"
stage="$out/peer-$mode"
mkdir -m 700 "$stage"
cd "$stage"
cp -R "$out"/{node,stream} .
cp -R "$here/restart" .
bash "$here/../server/consumer.sh" "$root" --packages
diff -qr "$out/app" app
diff -qr "$out/key_shares" key_shares
cp "$root/blood/net/iroh/stream/frame_port.blood" stream/
mkdir server
cp "$root"/blood/net/iroh/server/{admission,session,established,sync_sessions,sync_guest,retry}.blood server/
sed -e '/name: "bquic"/d' -e '/name: "iroh_datagram"/d' \
    -e 's/\.Net, //g;s/\.Fs, //g;s/, .Fs//g;s/, allow_ffi: true//g' \
    "$root/blood/net/iroh/server/package.blood" >server/package.blood
printf '%s\n' 'Workspace { toolchain: "0.0.25", members: ["node", "stream", "server", "restart", "app", "key_shares"] }' >workspace.blood
export BLOOD_OFFLINE=1 BLOOD_JOBS=1 BLOOD_TOOLCHAIN_AUTO=0
blood build restart "${opts[@]}" -o peer </dev/null
cd "$out"
bash "$here/check.sh" "$out" --consumer "$stage/peer"
