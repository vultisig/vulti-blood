#!/bin/sh
# Two sides of any program over tailcat, by Tailscale's own relay on this machine and with Tailscale's own client and server between
# them; neither side has to know. Needs root, Go's library and the peer (checks/net/tailcat-peer/README.md).
#
#   between.sh GO.so PEER SCRATCH HOST_COMMAND GUEST_COMMAND [SECONDS]
#
# The commands are run by a shell, each in a folder of its own, in a network that has nothing but loopback. In them:
#   {region}   a file: the region to start a server on (libtailcat.Net.server), in place of a choice by the public map
#   {roots}    a file: the relay's root certificate (libtailcat.Options.roots)
#   {address}  a file: the HOST writes its server's address to it, once it listens on 47823, 47824 or both
#   {dial}     a file: the GUEST dials the address in it. It is there before the guest is started
#   {way}      `relay` or `any`: whether direct paths are wanted (Options.relay_only)
# Four runs: the guest dials the host itself, by the relay and by any path; then {dial} is the address of a server of Go's, which hands
# each connection on to the host by a client of Go's, bytes and ends as they come. Good if both commands end with 0 within SECONDS
# (60); a host that is still there 5 s after its guest is stopped, and that is said, not counted.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
[ $# -ge 5 ] || { sed -n 2,19p "$0" >&2; exit 2; }
go=$(realpath "$1"); peer=$(realpath "$2"); mkdir -p "$3"; scratch=$(realpath "$3")
exec "$here/../libtailcat/live.sh" "$go" "$go" "$peer" "$scratch" between "$4" "$5" "${6:-60}"
