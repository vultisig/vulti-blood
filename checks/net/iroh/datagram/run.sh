#!/bin/bash
# Only synthetic payloads between two ephemeral IPv4 loopback sockets.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$here/../../../.." && pwd)
dir=$(mktemp -d "${TMPDIR:-/tmp}/iroh-datagram.XXXXXXXX")
printf 'Loopback workspace %s\n' "$dir"
cd "$dir"
mkdir datagram quic
cp "$root"/blood/net/iroh/datagram/*.blood datagram/
cp "$here/datagram_tests.blood" datagram/
cp "$here/fixture.blood" "$root/blood/net/iroh/quic/batch.blood" quic/
for owner in Connection Endpoint; do
    file=connection
    if [ "$owner" = Endpoint ]; then file=endpoint; fi
    for method in has_events deadline expire; do
        grep -F "pub fn $owner.$method(" "$root/blood/net/iroh/quic/$file.blood" | cut -d'{' -f1 > api
        grep -F "pub fn $owner.$method(" quic/fixture.blood | cut -d'{' -f1 > fake
        cmp api fake
    done
    for method in receive transmit sent; do
        side=send
        if [ "$method" = receive ]; then side=receive; fi
        grep -F "pub fn $owner.$method(" "$root/blood/net/iroh/quic/${file}_$side.blood" > api
        grep -F "pub fn $owner.$method(" quic/fixture.blood > fake
        cmp api fake
    done
done
printf 'Package { name: "bquic", caps: [] }\n' >quic/package.blood
printf 'Workspace { toolchain: "0.0.25", members: ["datagram", "quic"] }\n' >workspace.blood
export BLOOD_OFFLINE=1 BLOOD_TOOLCHAIN_AUTO=0 BLOOD_JOBS=1
blood test iroh_datagram "$@" </dev/null
