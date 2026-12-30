#!/bin/bash
# Build from the original framing sources in a disposable offline workspace.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$here/../../../.." && pwd)
out=${1:?provide a fresh output directory}
case "${2:-}" in ""|--consumer) ;; *) exit 2;; esac
mkdir -m 700 "$out"
out=$(cd "$out" && pwd)
cd "$out"
mkdir adapter stream
cp "$here"/{package,library}.blood adapter/
cp -R "$root/blood/net/iroh/node" node
cp "$root"/blood/net/iroh/stream/{app,frames}.blood stream/
# Take the exact queued-owner prefix, excluding the QUIC runner and endpoint.
owner="$root/blood/net/iroh/stream/owner.blood"
test "$(grep -c '^/// Claim exactly one task per node' "$owner")" = 1
sed '\@^/// Claim exactly one task per node@,$d' "$owner" >stream/owner.blood
cp "$here/stream-package.blood" stream/package.blood
printf '%s\n' 'Workspace { toolchain: "0.0.25", members: ["adapter", "node", "stream"] }' >workspace.blood
if [ "${2:-}" = --consumer ]; then
    bash "$here/../server/consumer.sh" "$root" --packages
    cp "$here"/{receiver,sender}.blood adapter/
    sed -i '/^    deps:/a\        Dep { name: "app", source: .Path { path: "../app" }, caps: [] }' adapter/package.blood
    sed -i 's/"iroh_frame"/"iroh_frame", "iroh_error_reason", "iroh_error_frame"/' adapter/package.blood
    sed -i 's/"stream"/"stream", "app", "key_shares"/' workspace.blood
fi
export BLOOD_JOBS=1 BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1
blood --version
blood build frame_probe --target linux-x64 --emit cdylib --release --opt z --emit-header frame_probe.h -o libframe_probe.so </dev/null
blood build frame_probe --target wasm32-unknown-unknown --emit cdylib --release --opt z -o frame_probe.wasm </dev/null
