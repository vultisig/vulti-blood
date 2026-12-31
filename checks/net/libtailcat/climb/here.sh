#!/bin/sh
# here.sh PEER SCRATCH WAY WHAT ROUNDS NAME=LIB.so ...: climb.py between two programs of this machine, in a network of loopback alone, with a relay of its own.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
[ "${INSIDE:-}" = 1 ] || exec env INSIDE=1 "$here/../../tailcat-peer/loopback.sh" "$here/here.sh" "$@"
peer=$1; mkdir -p "$2"; cd "$2"; shift 2; rm -f real.json fifo; cp "$here"/*.py "$here/../tc.py" .; mkfifo fifo
"$peer" serve -file real.json < fifo > relay.txt 2>&1 & exec 3> fifo
while [ ! -s real.json ]; do sleep 0.1; done
python3 -c 'import json; r = json.load(open("real.json")); open("root.pem", "w").write(r["derp_tls_cert"]); json.dump({"RegionID": 900, "RegionCode": "here", "Nodes": [{"Name": "900a", "RegionID": 900, "HostName": "127.0.0.1", "IPv4": "127.0.0.1", "IPv6": "none", "STUNPort": r["stun_port"], "DERPPort": r["derp_tls_port"]}]}, open("region.json", "w"))'
HOSTS=here,here python3 climb.py "$@"
