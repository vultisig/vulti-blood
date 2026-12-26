# WireGuard in Blood (`blood/net/wireguard`)

2026-12-26, Linux x86-64, upstream's own Blood 0.0.23 binary. An experiment: **nothing here ships, and no cryptographer has read it.**
Tags: **RAN** = seen in a run here; **READ** = from source only. "wireguard-go" is Tailscale's, v0.0.0-20261117232807-a1800e9c5305, the one tailcat v0.8.0 uses.

## Answer

- **It works with the real wireguard-go, both ways (RAN).** One `Tunnel` is one peer, both roles, no socket, no clock. With the same ephemeral key, index and time it
  makes the same bytes: 16,000 handshakes and 192,000 packets over two back ends and two seeds, 0 mismatches.
- **The timers are the same too (RAN).** Given the same programme of packets, a Blood on either side or both gives the same datagrams, sizes and milliseconds as two Go devices, through
  rekeys and keepalives. One race in wireguard-go is the exception (below).
- **Hostile input:** 320,000 datagrams from a stranger who knows the public keys and sees all traffic: no answer, no trap, nothing changed (RAN).
- **Speed:** a handshake takes 0.6 of wireguard-go's time, small packets 0.8, opening 1280 bytes 0.95. Sealing 1280 bytes is level to 5% slower: **not accepted yet**, by a hair.
- **Not tried:** real networks, sockets, tailcat itself, other systems and processors than Linux x86-64.
- The caller must check that an inner packet's source address is the peer's own: allowed IPs are not in here.

## The parts

| File | |
|---|---|
| `tunnel.blood` | sessions, sending, receiving, timers: send.go, receive.go, timers.go, constants.go |
| `noise.blood` | the handshake messages, MACs, cookie, time stamp: noise-protocol.go, cookie.go, tai64n.go. Private to the package |
| `hash.blood`, `replay.blood` | HMAC and HKDF over BLAKE2s and the 16-byte MAC (noise-helpers.go); the window of 8,128 counters (replay.go) |

There is no way in for a chosen ephemeral key: the tests give the tunnel another `std.sys.Random`, a service it cannot tell apart.

| Primitive | Whose |
|---|---|
| X25519, ChaCha20-Poly1305, BLAKE2s and its keyed mode, constant-time compare | upstream `std.crypto` |
| XChaCha20-Poly1305 (cookie replies) | our frozen `blood/xchacha`; std has none |
| HMAC and HKDF over BLAKE2s, replay window, TAI64N | written here; std has none |

## Run (RAN)

`checks/net/wireguard/run.sh`. The real `device` runs whole, with its goroutines and timers, in memory on Go's `testing/synctest` clock, so its own 120 s and 180 s pass at once.
The Blood is a program on a pipe. The back ends' machine code was checked to differ.

| What, each back end and seed | Result |
|---|---|
| KDF1 to 3, HMAC, hash, MAC on random input | 40,000 rounds each, 0 mismatches |
| Replay window against replay.go | 800,000 counters, 0 mismatches |
| Handshakes and packets byte for byte; about 900 with mac2 from a real cookie reply | 4,000 and 48,000, 0 mismatches |
| The same damaged, or with odd content | about 88,000: refused by both, or handed on alike |
| Hostile datagrams on a live session | 80,000, nothing changed |
| Perfect network, Blood first and Go first, inner sizes 20 to 1280 | 2 x 2,523 packets, all arrive, over 6 handshakes each |
| 5% lost, 5% doubled, 5% damaged, up to 0.4 s out of order, silences up to 300 s | 2 x 10,005 packets: about 90% arrive, none twice, none wrong; both ends rekeyed |
| Both ask at once | 2,000 times; see "For the owner" 1 |
| Wrong pre-shared key (also by one bit), wrong static keys, either side first | 8 cases, nothing goes through; the right keys do |
| Device under load; device set to ML-KEM | Go sends a cookie, and answers the Blood's next message, with mac2; the 1,348-byte messages are ignored |
| Nobody answers | both send 20 first messages, 5 to 5.334 s apart, and stop |
| Timeline, 100 programmes of 40 packets, 4 pairings | about 32,000 datagrams, all the same |
| Blood's own tests | 24 of 24, debug and `--release` |
| Broken copies, `broken.py` | 58 of 58 caught (`broken.txt`) |

Inner packets of 0 to 19 bytes cannot cross a real device: it drops what is no IP packet, on both ends, and so does the Blood. Go's own sealing code
sent them to the Blood, with other nonsense, and they were dropped as in receive.go.

**Vectors:** wireguard-go's own kdf_test.go, replay_test.go and tai64n_test.go. There are no official ones for whole handshakes; the byte comparison stands for them.

**What the checks missed at first.** The first run let 5 of 55 broken copies through: 3 for want of a test (an index given out twice, the handshake's keys kept, a peer
naming another key), 2 because the search for secrets had begun to overwrite what it looked for and knew too few of them. It now plants 30 first and must find all.
Two more copies, with `std.bytes.eq` for the constant-time compare, were not caught: at these fixed lengths it compiles without an early way out,
so nothing tells. They now compare byte by byte, and are caught.

## Secrets (`checks/net/wireguard/ct`, RAN)

- **Left in memory: none found**, on both back ends, after each step of a session and after each KDF alone: 30 values (private, ephemeral and pre-shared keys, X25519 results, every
  chaining, inner, cipher and session key) on the dead stack and in every writable page, runs of 8 bytes or more. Not searched: registers, and the limb forms inside X25519.
- **Found by it: std's `x25519` leaves its result on the stack** (32 bytes, one place). `noise.blood` clears 2 KiB of stack after each call. The compiler drops such a function
  if it has no result, so it has one.
- **Branches and addresses that depend on a secret** (valgrind, one full session): 29 places in the built-in back end, 31 in clang, each read. They ask for the verdict of a comparison or
  tag, compare the decrypted time stamp, read version and length of an authentic inner packet, or clear buffers of that length. None is in the hashes, the key schedule or a cipher.
  HMAC and the pre-shared key step have no conditional jump at all in the machine code. What that session does not reach was not read.
- Waiting inner packets are wiped when sent or dropped. Those handed out are the caller's.

## Where it differs from wireguard-go

| | |
|---|---|
| Top bit of the type (Tailscale's "retry") | Go masks it off for every kind of message; here such a message is dropped. Go sets it only with ML-KEM (READ) |
| Second keepalive after two packets | Go sets its timer again and its sender usually cancels it: a race, both outcomes RAN. Here never sent |
| No randomness from the system | Go's process ends; here nothing goes out and it is tried again after 5 s |
| Largest inner packet, clock | 65,488 bytes, so that the datagram fits in 65,535; milliseconds |

Kept as in Go: the time stamp is whitened (low 24 bits of the nanoseconds cleared, about 17 ms); one handshake at a time; the queue of 128 drops its oldest.
Left out: cookie replies as a loaded responder and with them the per-address rate limit (Go has it only under load), persistent keepalive, roaming, allowed IPs, MTU
in the padding (no difference at 1280).

## Speed (RAN)

`wgpeer bench` and `vn.test -bench`, one thread, median of 9 alternating runs of the best of 40 rounds, nanoseconds. Load average 10 to 11 on 4 cores (others were
working), so a few percent mean little. Go's side is its message functions alone, without its queues and without allocating a buffer, which the Blood's does.

| | Go | Blood, built-in | Blood, clang |
|---|---|---|---|
| A whole handshake, both sides | 616,961 | 375,866 (0.61) | 350,727 (0.57) |
| Seal, open 64 bytes | 187, 183 | 156, 148 (0.83, 0.81) | 159, 147 (0.85, 0.80) |
| Seal, open 1280 | 771, 827 | 789, 788 (1.02, 0.95) | 773, 776 (1.00, 0.94) |
| Seal, open 1279 (padded) | 774, 836 | 814, 789 (1.05, 0.94) | 798, 774 (1.03, 0.93) |

Of a 1280-byte seal, 757 ns are std's cipher itself, so the tunnel adds about 30.

## Gaps in upstream, for the fork's list

| Missing or wrong in 0.0.23 | What was done |
|---|---|
| `std.crypto.x25519` (so also `x25519_shared_into`) leaves the shared secret on the stack | cleared here; worth reporting |
| HMAC, HKDF over BLAKE2s; XChaCha20-Poly1305 | written here; `blood/xchacha` |
| `chacha20_poly1305_seal_spans` with a second span over 0 bytes takes about half as long again | the padded packet is put together first |
| A package may depend on another by path only inside one workspace | this checkout has none at its root; `stage.sh` copies the packages into one |

## For the owner

1. **Both sides asking in the same moment can stall, in wireguard-go as well.** Each answers the other and gives up its own handshake; its retry falls under the 5 s rule if it comes too early, and is then not set
   again. RAN with 20 ms delay: 109 of 30,000 with the Blood on one side, 128 of 30,000 between two of Go's. The rest settled in 5 to 31 s. The next packet either side sends gets it going, so inner TCP repairs it. In the app only
   the client dials, so it should be rare. Not changed.
2. **Keep a `Tunnel` as long as the peer may return.** Time stamps are remembered in it. A server that drops and remakes one will answer a recorded first message once more (it learns nothing from
   that, and no session comes of it). wireguard-go is the same.
3. A stranger who knows our public key can make us do one X25519 a message. wireguard-go sheds that only under load, with cookies, which are left out here. A relay could limit it.

## Commands

    . reports/fork/upstream-0.0.23/use.sh 23rel
    checks/net/wireguard/run.sh SCRATCH /opt/net/tailcat
    python3 checks/net/wireguard/broken.py SCRATCH
    checks/net/wireguard/stage.sh W && cd W && blood --db D test [--release] blood/net/wireguard

No download was made, no socket opened. go.sum is tailcat's; the Go harness adds one file to a copy of the `device` package and changes none of its own.
