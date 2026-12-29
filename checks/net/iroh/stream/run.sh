#!/bin/bash
# Stage the adapter and a synthetic stand-in for bquic in a fresh workspace.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$here/../../../.." && pwd)
dir=$(mktemp -d "${TMPDIR:-/tmp}/iroh-stream.XXXXXXXX")
printf 'Offline workspace %s\n' "$dir"
cd "$dir"
mkdir stream node quic
cp "$root"/blood/net/iroh/stream/*.blood stream/
cp "$root"/blood/net/iroh/node/*.blood node/
cp "$here/stream_tests.blood" stream/
cp "$here/fixture.blood" quic/
# Exercise the exact local QUIC stream identifiers, send buffers and
# reassembly without instantiating any endpoint, handshake or packet layer.
cp "$root"/blood/net/iroh/quic/{stream,byte_range,send_buffer,reassembly}.blood quic/
for method in read write writable finish; do
    grep -F "pub fn Connection.$method(" "$root/blood/net/iroh/quic/connection_streams.blood" > api
    grep -F "pub fn Connection.$method(" quic/fixture.blood > fake
    cmp api fake
done
for method in event deadline expire; do
    grep -F "pub fn Connection.$method(" "$root/blood/net/iroh/quic/connection.blood" > api
    grep -F "pub fn Connection.$method(" quic/fixture.blood > fake
    cmp api fake
done
grep -F "pub fn Endpoint.with<R>(" "$root/blood/net/iroh/quic/endpoint.blood" > api
grep -F "pub fn Endpoint.with<R>(" quic/fixture.blood > fake
cmp api fake
grep -F "pub fn Endpoint.event(" "$root/blood/net/iroh/quic/endpoint.blood" > api
grep -F "pub fn Endpoint.event(" quic/fixture.blood > fake
cmp api fake
for variant in Opened Readable Writable Closed; do
    grep -F "    $variant {" "$root/blood/net/iroh/quic/connection.blood" > api
    grep -F "    $variant {" quic/fixture.blood > fake
    cmp api fake
done
printf 'Package { name: "bquic", caps: [] }\n' >quic/package.blood
printf 'Workspace { toolchain: "0.0.25", members: ["node", "quic", "stream"] }\n' >workspace.blood
export BLOOD_OFFLINE=1 BLOOD_TOOLCHAIN_AUTO=0 BLOOD_JOBS=1
blood test iroh_stream "$@" </dev/null
