#!/bin/sh
# live.sh QEMU ROOT PEER TC_LIVE BLOOD_LIB_DIR GO_LIB_DIR SCRATCH [PAIR ...]   in checks/net/tailcat-peer/loopback.sh, so that nothing leaves this machine
# Server and client as Android arm64 programs under qemu-user on Android's own linker and libc, each by either library (blood-go: Blood's server, Go's client),
# through Tailscale's relay (tailcat-peer) on 127.0.0.1. The relay's certificate is put among ROOT's system roots: the libraries are the ones measured, unchanged.
set -u
# A phone has no /etc/ssl: this machine's is hidden, in a mount namespace of its own, so that Android's root folder is what is read.
if [ "${TL_INSIDE:-}" != 1 ]; then TL_INSIDE=1 exec unshare -m -- "$0" "$@"; fi
for d in /etc/ssl /etc/pki; do [ ! -d "$d" ] || mount -t tmpfs none "$d"; done
q=$1 root=$2 peer=$3 live=$4 blood=$5 go=$6; mkdir -p "$7"; cd "$7" || exit 1; shift 7
[ $# -gt 0 ] || set -- blood-blood go-blood blood-go go-go
unset SSL_CERT_FILE SSL_CERT_DIR   # an app on a phone has neither
umask 077; rm -f real.json fifo; mkfifo fifo
"$peer" serve -file real.json < fifo > relay.txt 2>&1 & relay=$!
exec 3> fifo; i=0; while [ ! -s real.json ] && [ $i -lt 100 ]; do sleep 0.1; i=$((i + 1)); done
python3 -I -c 'import json
r = json.load(open("real.json")); open("root.pem", "w").write(r["derp_tls_cert"])
json.dump({"RegionID": 900, "RegionCode": "test", "RegionName": "Test", "Nodes": [{"Name": "900a", "RegionID": 900, "HostName": "127.0.0.1", "IPv4": "127.0.0.1", "IPv6": "none", "STUNPort": -1, "DERPPort": r["derp_tls_port"]}]}, open("region.json", "w"))'
ca=$root/system/etc/security/cacerts; mkdir -p "$ca"; chmod 755 "$ca"; cp root.pem "$ca/$(openssl x509 -in root.pem -noout -subject_hash_old).0"
run() { "$q" ${QX:-} -L "$root" -E LD_LIBRARY_PATH="$1:/system/lib64" "$live" $2 2>&1 | grep -v 'linker: Warning'; }
bad=0
for p in "$@"; do
    s=${p%-*} c=${p#*-}; eval "s=\$$s c=\$$c"; rm -f address in; mkfifo in
    run "$s" "server region.json address" < in > server.txt & w=$!
    exec 4> in; i=0; while [ ! -s address ] && [ $i -lt 400 ]; do sleep 0.1; i=$((i + 1)); done
    echo "== $p (server-client)"; cat server.txt
    if [ -s address ]; then run "$c" "client address 1 1000 100000 1048576" | tee client.txt; [ "$(grep -c '^ok' client.txt)" = 5 ] || { bad=1; echo "FAILED $p"; }; else bad=1; echo "FAILED $p: no server"; fi
    exec 4>&-; wait $w
done
exec 3>&-; wait $relay; rm -rf address real.json; exit $bad
