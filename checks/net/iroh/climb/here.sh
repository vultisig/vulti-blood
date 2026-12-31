#!/bin/sh
# here.sh DELAY RELAY LIBCLIMB LIBVULTI_NET OUT PAIRS WHAT ...    ends.py between two processes on this machine, both by HTTPS through one iroh-relay that is DELAY ms away each way. Run by ../../tailcat-peer/loopback.sh in an empty folder.
# PAIRS: dialler:server with commas, as ours:ours,rust:rust
set -eu
here=$(cd "$(dirname "$0")" && pwd); d=$1 relay=$2 ours=$3 rust=$4 out=$5 pairs=$6; shift 6
mkdir -p certs; "$here/../relay/certs.sh" certs > /dev/null 2>&1
printf 'enable_relay = true\nhttp_bind_addr = "127.0.0.1:4101"\nenable_metrics = false\nenable_quic_addr_discovery = true\n[tls]\nhttps_bind_addr = "127.0.0.1:4100"\nquic_bind_addr = "127.0.0.1:7842"\nhostname = "localhost"\ncert_mode = "Manual"\nmanual_cert_path = "%s/certs/good.pem"\nmanual_key_path = "%s/certs/good.key"\nprod_tls = false\n' "$PWD" "$PWD" > relay.toml
"$relay" --config-path relay.toml > relay.log 2>&1 & r=$!; python3 -I "$here/../app/slow.py" "$d" 127.0.0.1:4200=127.0.0.1:4100 & s=$!; trap 'kill $r $s 2>/dev/null' EXIT; sleep 0.6
lib() { case $1 in ours | ways) echo "$ours" ;; *) echo "$rust" ;; esac; }
for p in $(echo "$pairs" | tr , ' '); do
    a=${p%:*} b=${p#*:}; rm -f address; LO=1 python3 -I "$here/ends.py" serve "$b" "$(lib "$b")" https://localhost:4200/ "$PWD/certs/ca.pem" "$PWD/address" > serve.log 2>&1 & v=$!
    i=0; while [ ! -s address ] && [ $i -lt 200 ]; do sleep 0.1; i=$((i + 1)); done
    LO=1 timeout 400 ${PROFILE:-} python3 -I "$here/ends.py" dial "$a" "$(lib "$a")" https://localhost:4200/ "$PWD/certs/ca.pem" "$PWD/address" "$@" 2> dial.err | sed "s/^{/{\"pair\": \"$p\", /" >> "$out"; tail -3 dial.err; kill $v; wait $v 2>/dev/null || :
done
