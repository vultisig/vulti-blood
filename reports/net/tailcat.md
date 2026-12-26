# tailcat in Blood, joined (`blood/net/tailcat`)

2026-12-26, Linux x86-64, upstream's Blood 0.0.23. **An experiment: nothing here ships, and no cryptographer has read any of it.** Stages 2, 4, 5 and 6 of `plan.md`,
by relay only. The parts have reports of their own: `addresses.md`, `derp.md`, `wireguard.md`, `tcp6.md`.

## Answer

**A Blood program and the real tailcat v0.8.0 talk to each other, each as client and as server**, through Tailscale's own DERP server, all on 127.0.0.1. There is no Go and no C of any package in the Blood
end: DERP, the NaCl box, WireGuard, IPv6 and TCP are Blood on upstream's `std`.

Ran with `checks/net/tailcat/live.sh` on the mended code, each back end by itself, in a network namespace that has only loopback:

| Run | libllvm | clang |
|---|---|---|
| Blood dials the real server, 1 MiB each way on 47823 and on 47824 | same bytes | same bytes |
| 200 connections one after the other | all came back | all came back |
| The real client dials Blood, 1 MiB each way | SHA-256 equal | SHA-256 equal |
| Blood dials Blood, 1 MiB each way, both ports | same bytes | same bytes |
| Blood dials the real server, 64 MiB each way, ten times | 10 of 10 (40 of 40 in a longer run) | 10 of 10 |
| The real client dials Blood, 64 MiB each way, ten times | 10 of 10 | 10 of 10 |
| Blood holds one connection to the real server for 140 s, a line a second | 140 of 140, slowest 2 ms | 140 of 140, 4 ms |
| The real client holds one to Blood for 140 s | 140 of 140, slowest 1 ms | 140 of 140, 1 ms |

- **The tunnel's keys were renewed under the held connections** (the 140 s holds cross the renewal at 120 s, each way, on each back end; the relay's handshake count shows the extra handshake). An earlier 260 s hold from Blood to the real server passed two renewals (260 of 260).
  WireGuard refuses keys older than 180 s, so the held connection living on is itself the proof.
- `blood test`: 18 of 18 (release), with a relay and a clock made in the test: 5% and 20% of packets lost, another pre-shared key, nobody there, a silent relay, 3,000 strangers, 20,000 packets of noise.
- Broken copies of the joining code: 33 of 33 caught (`checks/net/tailcat/broken.txt`). Five of them no longer fitted the code after direct paths came in, so for that time the number was an old one; mended and run again with SACK in. The program of these checks (`tool.blood`) did not build any more either, for want of a line `entry:` in its package; mended, and `tls.sh`, `rejoin.sh`, `choose.sh` and `live.sh` run again on both back ends. The first ever run caught 5 of 11, among the missed one that let a client use another's inner address; the code was right and the tests were too weak, so they were mended, and the later ones cover the silent relay joining again and what the drop-in library asks of a node (two of those got through at first and have tests now).

## What the speed test found

The first version of this report said that it works, and it had a fault: **of the transfers of 64 MiB each way from Blood to the real server, about 1 in 8 stood still for ever** (RAN). Those of 1 MiB, which is all
that had been tried, never did. Both windows were shut, and Blood's ACKs stood one byte too far for gVisor to look at; cause, repair and tests are in `tcp6.md` ("And what all of them missed").
Since then: 40 of 40 on each back end came back whole, and `live.sh` now moves 64 MiB ten times each way and then holds a connection through a key renewal. (Growing the live test this way first tripped a bug in the test's own driver, not in the code under test: its server ran on a fixed timer sized for the old, shorter test, so it shut down mid-hold and the peer timed out. The driver now sizes that window to the work and stops the server when the clients are done.)

A relay that does not let the node in for 10 s, or says nothing for 120 s, is given up (`RelaySilent`), as Tailscale's client does.

## Joining again (parity stage 1)

When the relay's connection is lost, `Node` says when to open another (`rejoin_at`) and goes on over it (`rejoin`): the tunnels, their keys and the TCP connections in them live on. The waits
are Tailscale's: the failures in a row squared times 10 ms, 5 s at most, by half less or more at random. As in magicsock, the relay's notice that it restarts changes nothing (READ).

`checks/net/tailcat/rejoin.sh` cuts every connection to the relay each 700 ms (RAN, each back end; the times are of single runs):

| | libllvm | clang |
|---|---|---|
| Blood dials the real server, plain, 64 MiB each way | whole, joined again 5 times, 3.5 s | whole, 7 times |
| The same over TLS | whole, 4 times, 3.1 s | whole, 10 times |
| The real client dials Blood, both cut off, 16 MiB each way | SHA-256 equal | SHA-256 equal |

The program from before fails the first at the first cut.

## Where it is not tailcat

| | tailcat | here |
|---|---|---|
| Direct paths | disco, STUN, UDP | none: such packets are dropped, and the other side stays on the relay |
| Clients of a server | kept for ever | at most 256. When they are taken, one who only said hello gives way after 5 s, one without a connection after 30 s of silence, one with one after 5 minutes |
| Its own network addresses | told to anyone who says hello | never told |
| TCP | gVisor: CUBIC, SACK | CUBIC, SACK (`tcp6.md`) |

A client that gave up its place and comes back gets a new tunnel, which no longer knows its old time stamps: a relay could then replay its recorded first message once and
be answered, which opens no session (`wireguard.md`, "For the owner" 2). tailcat has the same after each restart.

None of these changes what goes over the wire in a way the other side must know.

## Not covered

- **Public relays.** TLS works on loopback: `tls.md`.
- Choosing a relay, trying another of its region, more than one relay in an address, WebSocket.
- Real relays, NAT, real delay and loss, macOS, IPv6 outside the tunnel.
- Loss against the real tailcat: tried in Blood alone here, and TCP against gVisor in `tcp6.md`.

## Rerun

`checks/net/tailcat/README.md`.

2026-12-26, for the drop-in library: `Node.server` listens on no port until told (`listen`, `unlisten`); `call_again`, `ping`, `allow`, `busy`, `ends` are new; a relay lost after the server did not answer is joined again. 25 tests. When the server stopped listening by itself, the test against a client that speaks for another inside passed without testing anything; its broken copy showed it, and the test listens now.
