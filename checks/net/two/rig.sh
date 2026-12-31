#!/bin/bash
# rig.sh      the two halves of this folder on rented machines (checks/net/rig), by relays of our own under the names that the app knows, so that it is the app that people
# get and no public relay carries anything. Root. Nothing of a machine's own is changed for good: names and roots are there in a mount namespace of the test's alone.
#   rig.sh ca FOLDER                              once, anywhere: a root and a certificate of this test, for two days
#   rig.sh relays IROH_RELAY FOLDER               on the relays' machine: four relays on 3441 to 3444 (3451 to 3454 plain), until they are stopped
#   rig.sh with FOLDER RELAYS_ADDRESS COMMAND ... on the others: COMMAND where the four names lead there
set -eu
names="use1-1.relay.n0.iroh.link usw1-1.relay.n0.iroh.link euc1-1.relay.n0.iroh.link aps1-1.relay.n0.iroh.link"
what=$1; shift
case $what in
ca) mkdir -p "$1"; cd "$1"; san=; for n in $names; do san="$san,DNS:$n"; done
    openssl req -x509 -newkey ec -pkeyopt ec_paramgen_curve:P-256 -nodes -days 2 -subj "/CN=a root of this test" -addext basicConstraints=critical,CA:TRUE -keyout ca.key -out ca.pem 2> /dev/null
    openssl req -newkey ec -pkeyopt ec_paramgen_curve:P-256 -nodes -subj "/CN=relay" -keyout key.pem -out csr 2> /dev/null
    printf 'subjectAltName=%s\nextendedKeyUsage=serverAuth\n' "${san#,}" > ext
    openssl x509 -req -in csr -CA ca.pem -CAkey ca.key -CAcreateserial -days 2 -extfile ext -out cert.pem 2> /dev/null; rm -f csr ext ca.key ca.srl ;;
relays) relay=$1; d=$(cd "$2" && pwd); rs=; trap 'kill $rs 2> /dev/null' EXIT; i=0
    for n in $names; do i=$((i + 1))
        printf 'enable_relay = true\nhttp_bind_addr = "0.0.0.0:345%s"\nenable_metrics = false\nenable_quic_addr_discovery = false\nrelay_urls = ["https://%s./"]\n[tls]\nhttps_bind_addr = "0.0.0.0:344%s"\nhostname = "relay"\ncert_mode = "Manual"\nmanual_cert_path = "%s"\nmanual_key_path = "%s"\nprod_tls = false\n' $i "$n" $i "$d/cert.pem" "$d/key.pem" > "$d/relay$i.toml"
        "$relay" --config-path "$d/relay$i.toml" > "$d/relay$i.log" 2>&1 & rs="$rs $!"; done
    sleep 1; for r in $rs; do kill -0 $r || { echo "a relay did not start"; exit 1; }; done; echo "four relays"; wait ;;
with) d=$(cd "$1" && pwd); to=$2; shift 2
    base=${BASE:-344}; if [ "${INSIDE:-}" != 1 ]; then
        # Addresses that nobody has (198.18.0.0/15 is for tests) stand for the four, and go to four ports of the one machine.
        for i in 1 2 3 4; do iptables -w -t nat -C OUTPUT -d 198.18.0.$i -p tcp --dport 443 -j DNAT --to-destination "$to:$base$i" 2> /dev/null || iptables -w -t nat -A OUTPUT -d 198.18.0.$i -p tcp --dport 443 -j DNAT --to-destination "$to:$base$i"; done
        r=0; INSIDE=1 unshare -m "$0" with "$d" "$to" "$@" || r=$?
        for i in 1 2 3 4; do iptables -w -t nat -D OUTPUT -d 198.18.0.$i -p tcp --dport 443 -j DNAT --to-destination "$to:$base$i" 2> /dev/null || :; done; exit $r
    fi
    mount --make-rprivate /; t=$(mktemp -d); trap 'rm -rf "$t"' EXIT; { echo "127.0.0.1 localhost"; i=0; for n in $names; do i=$((i + 1)); echo "198.18.0.$i $n $n."; done; } > "$t/hosts"
    cat /etc/ssl/certs/ca-certificates.crt "$d/ca.pem" > "$t/roots"; mount --bind "$t/hosts" /etc/hosts; mount --bind "$t/roots" /etc/ssl/certs/ca-certificates.crt; "$@" ;;
*) echo "rig.sh ca|relays|with"; exit 2 ;;
esac
