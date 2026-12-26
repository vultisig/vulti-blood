# tailcat in Blood, joined (`blood/net/tailcat`)

2026-12-26, Linux x86-64, upstream's Blood 0.0.23. **An experiment: nothing here ships, and no cryptographer has read any of it.** Stages 2, 4, 5 and 6 of `plan.md`,
by relay only. The parts have reports of their own: `addresses.md`, `derp.md`, `wireguard.md`, `tcp6.md`.

## Answer

**A Blood program and the real tailcat v0.8.0 talk to each other, each as client and as server**, through Tailscale's own DERP server, all on 127.0.0.1. There is no Go and no C of any package in the Blood
end: DERP, the NaCl box, WireGuard, IPv6 and TCP are Blood on upstream's `std`.

Ran with `checks/net/tailcat/live.sh`, each back end by itself, in a network namespace that has only loopback:

| Run | libllvm | clang |
|---|---|---|
| Blood dials the real server, 1 MiB each way on 47823 and on 47824 | same bytes | same bytes |
| 200 connections one after the other | all came back | all came back |
| The real client dials Blood, 1 MiB each way | SHA-256 equal | SHA-256 equal |
| Blood dials Blood, 1 MiB each way, both ports | same bytes | same bytes |
| Blood holds one connection to the real server for 260 s, a line a second | 260 of 260, slowest 2 ms | 260 of 260, 2 ms |
| The real client holds one to Blood for 260 s | 260 of 260, slowest 2 ms | 260 of 260, 3 ms |

- **The tunnel's keys were renewed under the held connections.** The relay's count shows five handshakes to the real server from three Blood clients; the two more are the renewals at 120 and 240 s.
  In the other direction it follows from the time: WireGuard refuses keys older than 180 s.
- `blood test`: 12 of 12 (release), with a relay and a clock made in the test: 5% and 20% of packets lost, another pre-shared key, nobody there, 3,000 strangers, 20,000 packets of noise.
- Broken copies of the joining code: 11 of 11 caught (`checks/net/tailcat/broken.txt`, made before the last changes to `tcp6`; being run again). The first run caught 5 of 11, among the missed one that let a client use another's inner address.
  The code was right and the tests were too weak; they were mended.

## Where it is not tailcat

| | tailcat | here |
|---|---|---|
| Direct paths | disco, STUN, UDP | none: such packets are dropped, and the other side stays on the relay |
| Clients of a server | kept for ever | at most 64. One who only said hello gives way after 5 s, one who was in after 5 minutes of silence |
| Its own network addresses | told to anyone who says hello | never told |
| TCP | gVisor: CUBIC, SACK | NewReno, no SACK (`tcp6.md`) |

A client that gave up its place and comes back gets a new tunnel, which no longer knows its old time stamps: a relay could then replay its recorded first message once and
be answered, which opens no session (`wireguard.md`, "For the owner" 2). tailcat has the same after each restart.

None of these changes what goes over the wire in a way the other side must know.

## Not covered

- **TLS to the relay.** The tests use DERP over plain HTTP. Every real relay needs TLS with an ordinary certificate; upstream's `pkg/tls` has a client for that, and it is not joined yet.
- Giving up on a relay that says nothing: `Node` does not count the time to `Ready` or the 120 s of silence (`derp.md`); the test program has a limit of its own.
- Choosing a relay, joining again when the relay goes away, more than one relay in an address, WebSocket.
- Real relays, NAT, real delay and loss, macOS, IPv6 outside the tunnel.
- Loss against the real tailcat: tried in Blood alone here, and TCP against gVisor in `tcp6.md`.

## Rerun

`checks/net/tailcat/README.md`.
