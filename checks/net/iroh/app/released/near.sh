#!/bin/sh
# near.sh COMMAND ...: runs the command in a network of two machines on one cable: 10.9.0.1, where the command is, and 10.9.0.2, where
# `ip netns exec theirs` is. Nothing else is on it. Needs root.
set -eu
if [ "${NEAR:-}" != 1 ]; then NEAR=1 exec unshare -n -m "$0" "$@"; fi
mount --make-rprivate /; mkdir -p /run/netns; mount -t tmpfs none /run/netns
ip netns add theirs; ip link add ours type veth peer name far; ip link set far netns theirs
ip link set lo up; ip addr add 10.9.0.1/24 dev ours; ip link set ours up; ip route add default via 10.9.0.2
ip -n theirs link set lo up; ip -n theirs addr add 10.9.0.2/24 dev far; ip -n theirs link set far up; ip -n theirs route add default via 10.9.0.1
unset HTTPS_PROXY https_proxy HTTP_PROXY http_proxy ALL_PROXY all_proxy
sleep 2
"$@"
