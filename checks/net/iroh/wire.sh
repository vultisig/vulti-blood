#!/bin/bash
# Only the pure frame, integer, stream ID and error fixtures. No socket,
# TLS session, protected packet, credentials or handshake implementation.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$here/../../.." && pwd)
src="$root/blood/net/iroh/quic"
compiler=${1:?provide the local Blood compiler checkout}
shift
dir=$(mktemp -d "${TMPDIR:-/tmp}/iroh-wire.XXXXXXXX")
printf 'Offline wire workspace %s\n' "$dir"
git -C "$compiler" archive f81cf33ecc0d7737615fbbd2ed188653fbaedafd pkg/verify | tar -x -C "$dir"
cd "$dir"
mkdir -p quic/tls tls
cp "$src"/{wire,packet,packet_number,packet_number_tests,frame,varint,error,stream,frame_tests,varint_tests,error_tests,stream_tests}.blood quic/
cp "$src"/tls/{connection_id,text}.blood quic/tls/
# TransportError.show needs only the alert text and enum declarations.
# Copy those declarations unchanged, without a TLS session or key code.
awk '
    /^namespace tls$/ { print }
    /^pub enum (Alert|Rule|CertError) [{]$/ { print previous; copying = 1 }
    /^pub fn Alert.code[(]/ { copying = 1 }
    copying { print }
    /^}$/ { copying = 0 }
    { previous = $0 }
' "$root/blood/net/tls/types.blood" > tls/types.blood
test "$(grep -c '^pub enum ' tls/types.blood)" = 3
test "$(grep -c '^pub fn ' tls/types.blood)" = 1
printf 'Package { name: "tls", caps: [] }\n' >tls/package.blood
printf 'Package { name: "bquic", caps: [], deps: [Dep { name: "tls", source: .Path { path: "../tls" } }], test_deps: [Dep { name: "verify", source: .Path { path: "../pkg/verify" } }] }\n' >quic/package.blood
printf 'Workspace { toolchain: "0.0.25", members: ["quic", "tls", "pkg/verify"] }\n' >workspace.blood
export BLOOD_OFFLINE=1 BLOOD_TOOLCHAIN_AUTO=0 BLOOD_JOBS=1
blood test bquic "$@" </dev/null
