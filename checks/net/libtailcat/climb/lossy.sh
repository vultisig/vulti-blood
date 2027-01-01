#!/bin/bash
# lossy.sh LOSS MS WHAT ROUNDS NAME=LIB.so ...: climb.py on the rig's c alone, between two namespaces of its own, 2 x MS apart, that lose LOSS percent of what they send
# (netem). Only UDP between the two is delayed and lost, not the way to the relay. Everything it made is taken away again. To be run in run.sh's folder there, under the lock.
set -eu
loss=$1 ms=$2; shift 2
end() { set +e; for n in cx cy; do ip netns pids $n | xargs -r kill; sleep 0.2; ip link del v$n; ip netns del $n; done; nft delete table inet lossy; sysctl -qw net.ipv4.ip_forward=0; } 2>/dev/null
trap end EXIT; trap 'exit 1' TERM INT; end || true
[ "$(sysctl -n net.ipv4.ip_forward)" = 0 ]
i=1
for n in cx cy; do
    ip netns add $n; ip link add v$n type veth peer name eth0 netns $n; ip addr add 10.77.$i.1/24 dev v$n; ip link set v$n up
    ip -n $n link set lo up; ip -n $n addr add 10.77.$i.2/24 dev eth0; ip -n $n link set eth0 up; ip -n $n route add default via 10.77.$i.1
    # Bundles are cut into packets before they leave, as by a network card: else netem would lose a whole bundle for one packet.
    ip netns exec $n ethtool -K eth0 tx-udp-segmentation off gso off tso off >/dev/null
    # A band with the loss for what comes from the other one.
    tc qdisc add dev v$n root handle 1: prio bands 3 priomap 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0
    tc qdisc add dev v$n parent 1:3 handle 30: netem delay ${ms}ms loss "$loss%" limit 100000
    tc filter add dev v$n parent 1: protocol ip u32 match ip src 10.77.$((3 - i)).0/24 flowid 1:3
    i=$((i + 1))
done
sysctl -qw net.ipv4.ip_forward=1
# Between these two alone; the machine forwards nothing else.
nft 'table inet lossy { chain f { type filter hook forward priority 0; policy drop; ip saddr 10.77.0.0/16 ip daddr 10.77.0.0/16 accept; }; }'
NS=cx,cy CLIMB_NIC=eth0 timeout ${LIMIT:-280} python3 climb.py 4 "$@"
