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
for method in open read write writable finish; do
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
# The optional integration uses two ephemeral loopback ports. Only this
# disposable workspace gives the stream test target a Net capability.
target=iroh_stream
# Include node and stream regressions in the same compiler invocation.
combined=0
consumer=0
if [ "${1:-}" = --consumer ]; then
    consumer=1
    shift
    set -- --server -k "open app errors" "$@"
fi
if [ "${1:-}" = --workers ]; then
    combined=1
    shift
    set -- --server iroh_node iroh_stream "$@"
fi
if [ "${1:-}" = --loopback ] || [ "${1:-}" = --server ]; then
    if [ "$1" = --server ]; then target=iroh_server; fi
    shift
    mkdir datagram
    cp "$root"/blood/net/iroh/datagram/*.blood datagram/
    cp "$root"/blood/net/iroh/quic/batch.blood "$here"/../datagram/bridge.blood quic/
    for owner in Connection Endpoint; do
        file=connection
        if [ "$owner" = Endpoint ]; then file=endpoint; fi
        for method in receive transmit sent; do
            side=send
            if [ "$method" = receive ]; then side=receive; fi
            grep -F "pub fn $owner.$method(" "$root/blood/net/iroh/quic/${file}_$side.blood" > api
            grep -F "pub fn $owner.$method(" quic/bridge.blood > fake
            cmp api fake
        done
    done
    if [ "$target" = iroh_stream ] || [ "$combined" = 1 ]; then
        cp "$here"/../datagram/bridge_tests.blood stream/
        sed -i 's/test_caps: \[.Scheduler\]/test_caps: [.Scheduler, .Net]/; /test_caps:/a\    test_deps: [Dep { name: "iroh_datagram", source: .Path { path: "../datagram" }, caps: [.Net, .Clock, .Fs], allow_ffi: true }]' stream/package.blood
    fi
    sed -i 's/"node", "quic"/"node", "quic", "datagram"/' workspace.blood
fi
if [ "$target" = iroh_server ]; then
    mkdir server
    cp "$root"/blood/net/iroh/server/*.blood server/
    cp "$here"/../server/{server,qr}_tests.blood server/
    # Compare actual app bytes to the current Road frame parser in
    # isolation. The test uses only its buffer, never its TCP backend.
    {
        echo 'namespace iroh_server'
        sed -n -e '/^pub const MAX_FRAME:/p' -e '/^struct Tcp {/ ,/^}/p' \
            -e '/^fn frames(/,/^}/p' "$root/blood/net/road/pipe.blood"
    } >server/road.blood
    grep -q '^fn frames(' server/road.blood
    # Check only the connected methods implemented by each owner.
    sed -n '/^pub service Link {/,/^}/p' "$root/blood/ui_app/core/link.blood" >link
    check_methods() {
        owner=$1
        file=$2
        shift 2
        for method in "$@"; do
            grep -F "    fn $method(" link | sed 's/^    //;s/;$//' >api
            grep -F "pub fn $owner.$method(" "server/$file.blood" |
                sed -E "s/^pub fn $owner[.]([a-z]+)[(](mut )?[strg]: $owner(, )?/fn \1(/;s/ needs \{.*$//;s/ \{$//" >adapter
            cmp api adapter
        done
    }
    check_methods Established established send next over way
    check_methods SyncSessions sync_sessions send next over way met done keep
    check_methods SyncRetries retry tried
    check_methods SyncGuest sync_guest send next over way met done keep tried
    check_methods QrSessions qr_tests send next over way keep
    sed -i 's/"datagram"/"datagram", "server"/' workspace.blood
fi
if [ "$consumer" = 1 ]; then
    bash "$here/../server/consumer.sh" "$root"
fi
export BLOOD_OFFLINE=1 BLOOD_TOOLCHAIN_AUTO=0 BLOOD_JOBS=1
blood test "$target" "$@" </dev/null
