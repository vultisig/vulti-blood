#!/bin/bash
# run.sh put GO.so BLOOD.so [NAME=OTHER.so ...]    everything onto the rig (../../rig), and a relay of our own on c, at TCP 3410 and UDP 3411
# run.sh go WAY WHAT ROUNDS [NAME ...]             climb.py there, under the rig's lock; without names go and blood
# run.sh batch ...                                several of these under one lock
# run.sh done                                      the relay ends
# Wants RIG, RIG_WHO and RIG_KEY (rig.py), PEER=tailcat-peer-tls for put. Prints no address.
set -eu
here=$(cd "$(dirname "$0")" && pwd); rig="python3 $here/../../rig/rig.py"; D=/srv/tailcat
case $1 in
put)
    t=$(mktemp -d); trap 'rm -rf "$t"' EXIT; cp "$2" "$t/go.so"; cp "$3" "$t/blood.so"; shift 3
    for x in "$@"; do cp "${x#*=}" "$t/${x%%=*}.so"; done
    cp "$PEER" "$t/peer"; cp "$here/end.py" "$here/climb.py" "$here/../tc.py" "$t/"
    tar -C "$t" -czf "$t.tgz" .; $rig put "$t.tgz" tailcat.tgz; rm "$t.tgz"
    for m in a b c; do $rig run $m "mkdir -p $D && tar xzf /srv/tailcat.tgz -C $D && rm /srv/tailcat.tgz" 60; done
    $rig run c "cd $D; $(sed -n '/^# RELAY$/,/^# END$/p' "$0")" 90 ;;
go)
    way=$2 what=$3 rounds=$4; shift 4; [ $# -gt 0 ] || set -- go blood; l=; for x in "$@"; do l="$l $x=./$x.so"; done
    $rig run c "cd $D && ${ENVS:-} flock /srv/rig.lock timeout 590 python3 climb.py $way $what $rounds$l" 900 ;;
batch)
    # run.sh batch "WAY WHAT ROUNDS" ...: one after the other under one lock, ten minutes at most. NAMES="go blood old"
    shift; l=; for x in ${NAMES:-go blood}; do l="$l $x=./$x.so"; done; all=; for x in "$@"; do all="$all python3 climb.py $x$l;"; done
    $rig run c "cd $D && ${ENVS:-} flock /srv/rig.lock timeout 590 sh -c '$all'" 3600 ;;
done)
    $rig run c "cd $D; kill \$(cat relay.pid); echo ended" 30 ;;
esac
exit
# RELAY
kill $(cat relay.pid 2>/dev/null) 2>/dev/null; rm -f real.json fifo; mkfifo fifo
ip=$(curl -s http://169.254.169.254/metadata/v1/interfaces/public/0/ipv4/address)
(setsid sh -c "sleep 1000000 > fifo & echo \$\$ > relay.pid; exec env VN_RIG=1 VN_RELAY_PORT=3410 VN_STUN_PORT=3411 VN_RELAY_IP=$ip ./peer serve -file real.json < fifo > relay.txt 2>&1" &) ; for i in $(seq 100); do [ -s real.json ] && break; sleep 0.1; done
python3 - "$ip" <<'P'
import json, sys, subprocess
r = json.load(open("real.json")); ip = sys.argv[1]
open("root.pem", "w").write(r["derp_tls_cert"])
json.dump({"RegionID": 900, "RegionCode": "rig", "RegionName": "Rig", "Nodes": [{"Name": "900a", "RegionID": 900, "HostName": ip, "IPv4": ip, "IPv6": "none", "STUNPort": r["stun_port"], "DERPPort": r["derp_tls_port"]}]}, open("region.json", "w"))
for m in "ab":
    subprocess.run(["scp", "-q", "root.pem", f"{m}:/srv/tailcat/"], check=True)
print("the relay runs")
P
# END
