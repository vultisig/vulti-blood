# Direct paths: disco, STUN, UDP

2026-12-26. **Works on Linux, with the real tailcat both ways, also through two routers with address translation.** An experiment; no cryptographer has read it. Never run on a Mac, nor between two real networks.

`blood/net/disco` has Tailscale's disco messages in their NaCl box (by `blood/net/nacl`), STUN, and the way to one peer (`path.blood`), without sockets or a clock. `blood/net/tailcat/node.blood` uses it once it is told of a UDP socket (`Node.local`); without, all goes through the relay as before. The socket is the drop-in library's (`libtailcat/engine.blood`). Ported from magicsock's `endpoint.go` and tailcat's `tailcat.go` at the versions the app pins; no message, key or nonce of our own.

## What it does, as the original

| | |
|---|---|
| Own addresses | each local IPv4 one with the UDP port (loopback only if there is no other), and what STUN tells. Looked at again every 5 s while there is anything to do |
| STUN | asks the relay, up to 4 times 300 ms apart; again every 20 to 26 s while something was sent in the last 45 s |
| Telling the peer | call-me-maybe through the relay: to all peers when one's own addresses change, to a new client after its first hello, by a client once it is let in; before calling, if what STUN told is older than 27 s, STUN first |
| Trying | on sending without a trusted path: a ping to each address known of the peer, each at most every 5 s; at a call-me-maybe, all at once; at `tc_client_disco_ping`, all at once. A ping from an address not known makes it one |
| Choosing | the first pong; then another only if better: 1 point for each percent quicker, 50 for loopback, 30 for link-local, 20 for a private address, 10 for IPv6, and by more than 1 |
| Trusting | 6.5 s after each pong; a ping every 3 s while something was sent in the last 45 s; without trust, packets go both ways |
| Giving up | a pong not there after 5 s on an untrusted best path: the relay carries alone |
| The relay lost | a trusted direct path carries on and takes new connections |

## What ran

| Check | Result |
|---|---|
| Ten disco packets and three of STUN made by Tailscale's own code (`tailcat-peer disco`) | read, and made again to the byte; cut and changed ones refused |
| Which address is better: Tailscale's own table (TestBetterAddr), without its path sizes and relays | the same, and 5 cases more at the borders |
| Two nodes over a made network: two routers, one local network, no UDP, a path that dies, another network, idle, strangers, the relay gone | 9 tests pass |
| `checks/net/disco/broken.py` | 30 of 30 caught. The first run missed 4 and one copy was not a fault; tests added |
| `live.sh ... direct:X-Y` on one machine: Blood-Blood, Go-Blood, Blood-Go, Go-Go | direct within 20 ms of the first `disco_ping`, 32 MiB there and back, still direct after 8 s |
| `homes.sh`: two homes, each behind a router of Linux's (nftables, port kept), relay and STUN between them; all four pairings | direct through both routers; 16 MiB there and back; still direct after 35 s of silence. 5 runs each: always at the first `disco_ping`s |
| the same with routers that take another port for each destination, and with UDP blocked | no direct path, as with Go on both ends; the relay carries |
| the same without translation | the home's own address is used |
| the relay ends while the path is direct | 4 MiB there and back, and a new connection 12 s later, as Go |
| the client gets another address in the middle of a connection (`MOVES=1`): the same connection goes on, direct again after | Blood moves: 3 to 7 s; Go moves, Blood stays: 1.5 to 9.5 s (13 of 13); Go with Go: 1.5 to 7.7 s (5 of 5) |
| all of `live.sh` again with `TS_DEBUG_NEVER_DIRECT_UDP=1` (Tailscale's own switch, which ours reads too) | passes: the relay alone |

Three faults the lab showed, all mended: our `disco_ping` kept to the 5 s between pings where Go's does not, so a path took 5 s that Go had at once; a direct path stood still while the relay was away; and after a change of address the connection to the relay was believed in for minutes. One thing is not explained: with the build before that last change, a Go client that had moved did not get back to a direct path to a Blood server within 40 s, once in one run; the relay carried. It has not happened since. (2026-12-27: it is Go's own. With Go at both ends 2 of 3 moves found no direct path within 40 s: `parity-2.md`.)

If nobody calls `disco_ping`, two sides that call each other at the same moment can miss one another's first pings and find the path at the second try, 5 s later. So it is in the original; the app asks after 1, 3 and 6 s.

## Missing against Go

| | Effect |
|---|---|
| IPv6: no socket for it, and upstream's std tells only IPv4 addresses | networks with IPv6 alone, and homes whose IPv4 cannot be passed, stay on the relay |
| Port mapping on the router (UPnP, NAT-PMP, PCP) | none against the app: its Go is built without it (`ts_omit_portmapper`, `parity-2.md`) |
| STUN from one relay alone, so a router that changes ports is not recognised, and its fixed port not tried | no path there anyway, but for ports opened by hand |
| News of a changed network from the system | looked for every 5 s instead, so each client and server wakes that often: fine on a Mac, not for a phone's battery. A new network that gives the same address is not noticed |
| A WireGuard packet from an address not known | dropped, Go tries it: the peer's ping makes it known |
| Path size probing, Tailscale's UDP relays | tailcat has them off, or the app cannot use them |
| Speed: one packet for each system call | `speed.md` |

## For the owner

A true run between two networks needs the Mac on one and a phone or another machine on the other; the app itself is the best peer for it.
