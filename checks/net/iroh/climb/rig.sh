#!/bin/bash
# rig.sh, on the rig's desk (c; checks/net/rig/README.md), from its folder /srv/iroh, where `lay` has put everything:
#   rig.sh lay                             the files from /srv/iroh-* here and to the two others; certificates of our own; the relay up
#   rig.sh relay up|down
# The first set of machines is a and b with the relay on c itself; SET=2: d and e with the relay on f, and a lock of its own.
#   rig.sh run OUT ROUNDS PAIRS DIALLER SERVER WHAT ...    PAIRS dialler:server with commas (ours, ways: the same with several paths in a connection, before: the ours that libclimb0.so holds, rust, rustrelay), in turn, ROUNDS times: lines of JSON after OUT. DIALLER, SERVER: a, b or c. Under the rig's lock.
#   rig.sh nets                            on both a network of its own behind a router (address translation), where the faults are; with NET=1 `run` has its ends there
#   rig.sh bad 'NETEM' [MTU]               what `tc netem` shall do in each direction of both ("" for nothing)
#   rig.sh cases OUT ROUNDS PAIRS WHAT ... each of CASES (NAME=NETEM;...), with NET=1, d to e
# FAULT='AFTER COMMAND': beside each dialler, AFTER seconds in, COMMAND runs here ($d, $s: the machines, $k: the server's kind)
set -u
cd /srv/iroh 2> /dev/null || { mkdir -p /srv/iroh; cd /srv/iroh; }
on() { if [ "$1" = c ]; then bash -c "$2"; else ssh -o BatchMode=yes "$1" "$2"; fi; }
if [ "${SET:-1}" = 2 ]; then two="d e" r=f lock=/srv/rig2.lock; else two="a b" r=c lock=/srv/rig.lock; fi
host=$(on "$r" "curl -s http://169.254.169.254/metadata/v1/interfaces/public/0/ipv4/address" | tr . -).sslip.io; url=https://$host:3310/
stop_relay() { on "$r" "cd /srv/iroh; [ -f relay.pid ] && kill \$(cat relay.pid); rm -f relay.pid"; }
start_relay() { on "$r" "cd /srv/iroh; setsid nohup ./iroh-relay --config-path relay.toml > relay.log 2>&1 < /dev/null 9>&- & echo \$! > relay.pid"; }
case $1 in
lay)
    for f in ends.py rig.sh libclimb.so libvulti_net.so iroh-relay; do [ -f "/srv/iroh-$f" ] && cp "/srv/iroh-$f" "$f.new" && mv "$f.new" "$f"; done
    ca=ca-$r.pem; if [ ! -f "$ca" ]; then
        key() { openssl ecparam -name prime256v1 -genkey -noout | openssl pkcs8 -topk8 -nocrypt -out "$1.key"; }
        key ca; openssl req -x509 -new -key ca.key -sha256 -days 30 -subj "/CN=rig" -out ca.pem -addext basicConstraints=critical,CA:TRUE -addext keyUsage=critical,keyCertSign
        key good; openssl req -new -key good.key -subj "/CN=relay" -out good.csr
        printf 'subjectAltName=DNS:%s\nbasicConstraints=critical,CA:FALSE\nkeyUsage=critical,digitalSignature\nextendedKeyUsage=serverAuth\n' "$host" > good.ext
        openssl x509 -req -in good.csr -CA ca.pem -CAkey ca.key -CAcreateserial -days 20 -extfile good.ext -out good.pem 2> /dev/null; cp ca.pem "$ca"; cp good.pem "good-$r.pem"; cp good.key "good-$r.key"
    fi
    printf 'enable_relay = true\nhttp_bind_addr = "[::]:3300"\nenable_metrics = false\nenable_quic_addr_discovery = true\n[tls]\nhttps_bind_addr = "[::]:3310"\nquic_bind_addr = "[::]:7842"\nhostname = "%s"\ncert_mode = "Manual"\nmanual_cert_path = "/srv/iroh/good.pem"\nmanual_key_path = "/srv/iroh/good.key"\nprod_tls = false\n' "$host" > "relay-$r.toml"
    on "$r" "mkdir -p /srv/iroh"; stop_relay
    if [ "$r" = c ]; then cp "relay-$r.toml" relay.toml; cp "good-$r.pem" good.pem; cp "good-$r.key" good.key; else
        scp -q iroh-relay "$r:/srv/iroh/"; for f in relay.toml good.pem good.key; do scp -q "${f%.*}-$r.${f#*.}" "$r:/srv/iroh/$f"; done
    fi
    for m in $two; do ssh "$m" mkdir -p /srv/iroh; scp -q ends.py lib*.so "$m:/srv/iroh/"; scp -q "$ca" "$m:/srv/iroh/ca.pem"; done
    start_relay; sleep 1; on "$r" "cat /srv/iroh/relay.log; ss -lntup | grep -c iroh-relay" ;;
relay) if [ "$2" = up ]; then start_relay; else stop_relay; fi ;;
run)
    out=$2 rounds=$3 pairs=$4 d=$5 s=$6; shift 6
    exec 9> "$lock"; flock 9
    lib() { case $1 in ours | ways) echo libclimb.so ;; before) echo libclimb0.so ;; *) echo libvulti_net.so ;; esac; }
    in=; if [ -n "${NET:-}" ]; then
        # As a router at home does: what nobody asked for is dropped. Accepted, it would take the port that the one behind it is about to use.
        in="ip netns exec v"; for m in $two; do ssh "$m" "nft 'add chain ip homes in { type filter hook input priority -10; }; flush chain ip homes in; add rule ip homes in iifname eth0 udp dport 1024-65535 ct state new drop'"; done
        trap 'for m in $two; do ssh "$m" "nft flush chain ip homes in; nft delete chain ip homes in"; done' EXIT
    fi
    kinds=$(echo "$pairs" | tr , '\n' | cut -d: -f2 | sort -u)
    for k in $kinds; do on "$s" "cd /srv/iroh; rm -f address-$k; setsid nohup $in python3 ends.py serve $k ./$(lib "$k") $url ca.pem address-$k > serve-$k.log 2>&1 < /dev/null 9>&- & echo \$! > serve-$k.pid"; done
    for k in $kinds; do
        for _ in $(seq 60); do on "$s" "cat /srv/iroh/address-$k 2> /dev/null" > "to-$k"; [ -s "to-$k" ] && break; sleep 0.5; done
        [ -s "to-$k" ] || echo "no address of $k" >&2
        [ "$d" = c ] || scp -q "to-$k" "$d:/srv/iroh/"
    done
    for r in $(seq "$rounds"); do for p in $(echo "$pairs" | tr , ' '); do
        a=${p%:*} b=${p#*:} k=${p#*:}
        [ -z "${FAULT:-}" ] || { sleep "${FAULT%% *}"; eval "${FAULT#* }"; } 9>&- > /dev/null 2>&1 &
        on "$d" "cd /srv/iroh; $in timeout ${LIMIT:-300} python3 ends.py dial $a ./$(lib "$a") $url ca.pem to-$b $* 2> dial.err || { echo '{\"what\": \"ended by force\"}'; tail -2 dial.err >&2; }" | sed "s/^{/{\"pair\": \"$p\", \"round\": $r, ${CASE:+\"case\": \"$CASE\", }/" >> "$out"; wait
    done; done
    for k in $kinds; do on "$s" "kill \$(cat /srv/iroh/serve-$k.pid)"; done ;;
nets)
    for m in $two; do ssh "$m" "ip netns del v 2> /dev/null; ip link del v0 2> /dev/null; ip netns add v; ip link add v0 type veth peer name v1 netns v; ip addr add 10.77.0.1/24 dev v0; ip link set v0 up
        ip netns exec v sh -c 'ip addr add 10.77.0.2/24 dev v1; ip link set v1 up; ip link set lo up; ip route add default via 10.77.0.1'
        sysctl -qw net.ipv4.ip_forward=1; nft 'add table ip homes; flush table ip homes; add chain ip homes out { type nat hook postrouting priority 100; }; add rule ip homes out ip saddr 10.77.0.0/24 oifname != v0 masquerade'
        mkdir -p /etc/netns/v; grep ^nameserver /run/systemd/resolve/resolv.conf > /etc/netns/v/resolv.conf; echo '$(on "$r" "curl -s http://169.254.169.254/metadata/v1/interfaces/public/0/ipv4/address") $host' > /etc/netns/v/hosts; ip netns exec v curl -s -o /dev/null -w '%{http_code} %{time_connect}\n' --cacert /srv/iroh/ca.pem $url"; done ;;
bad)
    for m in $two; do ssh "$m" "tc qdisc del dev v0 root 2> /dev/null; ip netns exec v tc qdisc del dev v1 root 2> /dev/null; ip link set v0 mtu ${3:-1500}; ip netns exec v ip link set v1 mtu ${3:-1500}; [ -z '$2' ] || { tc qdisc add dev v0 root netem limit 20000 $2; ip netns exec v tc qdisc add dev v1 root netem limit 20000 $2; }"; done ;;
cases)
    out=$2 rounds=$3 pairs=$4; shift 4; set -- "$@"
    IFS=';'; for x in $CASES; do unset IFS; n=${x%%=*} how=${x#*=}; mtu=1500; case $n in mtu*) mtu=${n#mtu} how= ;; esac
        "$0" bad "$how" "$mtu"; NET=1 CASE=$n "$0" run "$out" "$rounds" "$pairs" ${two% *} ${two#* } "$@"; IFS=';'; done; unset IFS; "$0" bad "" ;;
esac
