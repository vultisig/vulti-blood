#!/bin/bash
# homes.sh LIBCLIMB LIBVULTI_NET IROH_RELAY WORK DIALLER:SERVER MS FAULT WHAT ...    two devices behind a router each, on this machine, and a relay between; needs root, `ip`, `nft`, `tc`.
# MS: from a router to the middle, one way (0 for a kernel without netem). FAULT: "-" or 'AFTER COMMAND', with functions: moved (the dialler has another address and the app is told), noudp, udp, gone, back, relay_down, relay_up.
set -u
here=$(cd "$(dirname "$0")" && pwd); ours=$1 rust=$2 relay=$3 w=$4 pair=$5 ms=$6 fault=$7; shift 7; mkdir -p "$w"; cd "$w" || exit 1
all="vm vra vrb va vb"; clean() { for n in $all; do ip netns pids $n 2> /dev/null | xargs -r kill -9 2> /dev/null; ip netns del $n 2> /dev/null; done; }; trap clean EXIT; clean
for n in $all; do ip netns add $n; ip netns exec $n ip link set lo up; done
ip netns exec vm sysctl -qw net.ipv4.ip_forward=1; ip netns exec vm ip addr add 203.0.113.1/32 dev lo
home() { # router, host, wan address, lan
    ip link add w$1 netns vm type veth peer name wan netns $1; ip netns exec vm sh -c "ip addr add $3.1/24 dev w$1; ip link set w$1 up"; ip netns exec $1 sh -c "ip addr add $3.2/24 dev wan; ip link set wan up; ip route add default via $3.1; sysctl -qw net.ipv4.ip_forward=1"
    ip link add lan netns $1 type veth peer name eth netns $2; ip netns exec $1 sh -c "ip addr add $4.1/24 dev lan; ip link set lan up"; ip netns exec $2 sh -c "ip addr add $4.2/24 dev eth; ip link set eth up; ip route add default via $4.1"
    ip netns exec $1 nft "add table ip h; add chain ip h out { type nat hook postrouting priority 100; }; add rule ip h out oifname wan masquerade; add chain ip h in { type filter hook input priority -10; }; add rule ip h in iifname wan ct state new drop; add chain ip h stop { type filter hook forward priority 0; }"
    [ "$ms" = 0 ] || for d in wan lan; do ip netns exec $1 tc qdisc add dev $d root netem limit 20000 delay ${ms}ms; done; }
home vra va 198.51.100 10.1.0; home vrb vb 192.0.2 10.2.0
mkdir -p certs; "$here/../relay/certs.sh" certs > /dev/null 2>&1; url=https://localhost:3310/
printf 'enable_relay = true\nhttp_bind_addr = "0.0.0.0:3300"\nenable_metrics = false\nenable_quic_addr_discovery = true\n[tls]\nhttps_bind_addr = "0.0.0.0:3310"\nquic_bind_addr = "0.0.0.0:7842"\nhostname = "localhost"\ncert_mode = "Manual"\nmanual_cert_path = "%s/certs/good.pem"\nmanual_key_path = "%s/certs/good.key"\nprod_tls = false\n' "$PWD" "$PWD" > relay.toml
for n in va vb; do mkdir -p /etc/netns/$n; echo "203.0.113.1 localhost" > /etc/netns/$n/hosts; echo "nameserver 203.0.113.1" > /etc/netns/$n/resolv.conf; done
relay_up() { ip netns exec vm "$relay" --config-path relay.toml > relay.log 2>&1 & rp=$!; }; relay_down() { kill -9 $rp; }
moved() { ip netns exec va sh -c 'ip addr add 10.1.0.3/24 dev eth; ip addr del 10.1.0.2/24 dev eth; ip addr add 10.1.0.3/24 dev eth 2> /dev/null; ip route replace default via 10.1.0.1'; ip netns pids va | xargs -r kill -USR1 2> /dev/null; }
noudp() { ip netns exec vra nft add rule ip h stop meta l4proto udp drop; }; udp() { ip netns exec vra nft flush chain ip h stop; }
gone() { ip netns exec vra nft add rule ip h stop drop; }; back() { udp; }
relay_up; sleep 0.5; lib() { case $1 in ours | ways) echo "$ours" ;; *) echo "$rust" ;; esac; }; a=${pair%:*} b=${pair#*:}; rm -f address
ip netns exec vb env LO=1 ${SENV:-X=1} python3 -I "$here/ends.py" serve "$b" "$(lib "$b")" $url "$PWD/certs/ca.pem" "$PWD/address" > serve.log 2>&1 &
[ -z "${LOOK:-}" ] || { sleep 1; ip netns exec vb curl -sv --max-time 3 --cacert certs/ca.pem $url 2>&1 | head -8; ip netns exec vb ip r; ip netns exec vrb ip r; cat relay.log; cat serve.log; }
for _ in $(seq 100); do [ -s address ] && break; sleep 0.1; done; [ -s address ] || { echo "no address"; tail -3 serve.log; exit 1; }
[ "$fault" = - ] || { sleep "${fault%% *}"; eval "${fault#* }"; } &
ip netns exec va env LO=1 ${DENV:-X=1} python3 -I "$here/ends.py" dial "$a" "$(lib "$a")" $url "$PWD/certs/ca.pem" "$PWD/address" "$@" 2> dial.err; tail -3 dial.err
