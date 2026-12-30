# Direct paths by iroh: a plan

Nothing of this is written yet. All of it READ, in iroh, iroh-relay, noq and noq-proto 1.7.0, rustls 0.23.48, and `DwieDave/bquic` at 76efae72 (MIT).

## What it is worth

Today our iroh goes by relays alone, and that works with every released app: the released one tries for a direct path and stays at the relay when we do not answer. A person has a direct path already in two cases: on one network by Bonjour, and elsewhere by tailcat, which has its own. So direct paths by iroh matter when iroh carried the session and the two are not on one network: less delay, large files faster, and less load for relays that are free and limited. They do not make a session possible that is not possible now.

## What the real one does

1. **Its own address**: it asks relays over QUIC on UDP port 7842 at which address they see it (frames 0x9f81a6 and 0x9f81a7), every 5 minutes and when the network changes, and it knows its local ones from the system.
2. **More than one path in a connection**: draft-ietf-quic-multipath-21. Up to 8 paths, each with connection IDs, packet numbers and acknowledgments of its own (frames 0x3e, 0x3f, 0x3e75 to 0x3e7c). Agreed in the handshake by a parameter; without it all is as now.
3. **Through the routers**: frames of iroh's own (0x3d7f90 to 0x3d7f94). The accepter names its addresses, the dialler names its own and begins a round, and both send to all addresses of the other, so that both routers let the answers in. A new round after 5 s at the soonest, and after 60 s to find something better.
4. **The choice**: a direct path before the relay, always. Among direct ones the shortest round trip, IPv6 with 3 ms in its favour, and no change for less than 5 ms. A direct path that is silent for 15 s goes, the relay's after 30 s. The relay's path stays open beside it.

## What there is to build on

- Our QUIC (`iroh/quic`) has one path. Its packet numbers, acknowledgments, loss recovery, congestion and size search are for that one. This is the large part.
- `DwieDave/bquic` has 2 and 3 in Blood (`paths.blood`, 777 lines, `nat.blood`, 257), but over an engine of another build, which takes its cryptography from OpenSSL. To be read and followed with credit, not copied in as it is.
- Tailcat's UDP sockets, local addresses and look at a changed network (`libtailcat/engine.blood`).

## One question before the first line

**The nonce of a packet on another path.** Ours is the packet's IV XOR its number. With several paths under one key the numbers repeat, so the draft puts the path's number in front: 32 bits of path, then 64 of packet number, XOR the IV (rustls, `Nonce::for_path`). For path 0, the only one today, that is bit for bit what we have. It is the original's own rule, but it is a nonce, so the coordinator and the secrets session should say yes before it is written. What has to hold: a path's number is never used again in a connection, and a key counts its packets over all paths together.

## Steps

Each can go to main by itself, and iroh stays as it is until step 4.

1. **Paths in the engine**, offered to nobody: number spaces, IDs, acknowledgments, recovery and size search for each path; the frames; the nonce. Tests: bquic's own as before with one path; two paths in the network in memory, with loss on one and one that dies; rustls's published vectors for the nonce; the fuzzer.
2. **Against the real one**, still by the relay: the parameter is offered, path 0 goes on with the new acknowledgments. Tests: all parts of `app.py`, `bad.py`, the released engine. Here the released app would first notice us, and here most could go wrong.
3. **UDP and addresses**: sockets for IPv4 and IPv6 in the node's thread, local addresses, the question to the relay. Tests: against the real relay's own service on this machine.
4. **Through the routers, and the choice.** Tests: `netlab.py`'s homes (one router, hard routers, no UDP, a path that dies, another network), ours with the real one, each as dialler and accepter, and beside the real one with itself. Public relays: a few runs with test keys at the end.
5. **The app**: `is_direct`, so that the Inbox says "direct"; the wake-ups of an idle connection counted; battery on a phone.

A device with a direct path tells its addresses, those of the local network too, to the device it is connected with, as the released app does today. That device has proved its key by then, but it may be a stranger who knows ours. The released app does the same; ours could wait until the device is known to be the vault's. That is a choice for the owner, at step 4.
