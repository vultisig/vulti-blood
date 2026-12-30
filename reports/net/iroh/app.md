# iroh behind the road's 15 calls

2026-12-30, run again after main's e1ff0590 came in, Linux x86-64, one machine, a network of loopback alone but where it says otherwise, Blood 0.0.23 and 0.0.25, release. **Unaudited; no app provides it: they have `road.second.None`.** By a relay alone; direct paths are stage 2. RAN = run here, READ = read in source.

`blood/net/iroh/app` (`iroh_app.Iroh`, a `road.second.Second`) is what vulti-net is to the released app: its protocol names, first byte, address, 15 s for a silent stranger, 16 waiting for each kind, 5 s for `finish`, close code 0. One thread for a node; name lookups, TCP connections and iOS's word on a certificate have threads of their own.

## RAN

Against **the released app's own library**, `crates/vulti-net` at 3f6bfc16 with iroh 1.7.0, through the real iroh-relay 1.7.0. `released.sh` builds it with one change: relays and roots come from the environment.

| `app.py`, part | Checks | |
|---|---:|---|
| `plain`, `tls` | 36, 36 | Blood to Blood, Blood to released, released to Blood; both kinds; the accepter speaks first; 3 MB and 2 MB at once; the last 200 KB, the end and hanging up at once |
| `far` | 9 | each at a relay of its own, 100 KB each way; the first packet waits for the relay and is not lost |
| `ends` | 15 | half-closed, hung up from either side, node closed |
| `together` | 8 | bytes with and right after the first one |
| `nobody` | 16 | nobody there, no address, cancelled during and before, a node that ends; the same key gives the released app's address |
| `strangers` | 4 | silent: dropped after 15 s by both; another first byte: at once by both |
| `many` | 4 | 20 dials and nobody accepting: 16 wait |
| `relay_lost` | 3 | killed for 2 s: goes on |
| `home` | 6 | the home relay is gone for good: the address names the other after 20 s, the released app's after 47 to 51 s |
| `changed` | 1 | the relay is back but the next attempt is seconds off: `changed` tries at once |

138 of 138, each on both compilers. The relay's client refuses a second login challenge since c00ddcc0, and still gets in everywhere: 39 of 39 in `relay-live.sh`, `relay-tls.sh`, `relay-lost.sh` and `live.sh`. `broken.py`: 15 of 15 planted faults seen. Unit tests: app 4, relay 39, link 4, node 43, stream 15, datagram 5, all pass.

**In the road** (`checks/net/iroh/road/run.sh`): `road.py`'s part `second` with the port in the stand-in's place, 25 of 25 on both compilers. When both ways answer, the first to connect carries the session and the other is counted beside it, as in the released apps. "iroh first, tailcat too" was a race that tailcat won 7 times of 7 with the stand-in too; now tailcat's relay is 0.1 s further away in that check, and iroh is first every time (3 runs with the stand-in, 3 with the port).

**Fuzzing** (`checks/fuzz/net`, 2026-12-30, together with the fuzz session's drivers): `irohrelay`, what a relay sends, whole and in pieces, and `irohaddress`, a device's address and the requests made of it. **One fault found and mended:** a relay, or whatever answers at its address, could stop the whole app with a status line like `HTTP/1.0 2` and a letter of several bytes, because a piece of text was cut in the middle of it (`checks/fuzz/found/irohrelay`, a unit test, red before). My own first target had missed it in 460,000 inputs. Since then 2.9 million inputs for the relay and 0.8 million for addresses, nothing more. 16 of 16 planted faults in these, the relay's URLs and QUIC caught.

**By iroh's own public relays** (`public.py`, two runs, keys made for them, 50 KB each way for each connection): the port with itself and with the released app's library, each dialling the other, both kinds. 21 of 21 on 0.0.23; on 0.0.25 28 of 28, 7 of them the released library with itself, to compare. The four relays of the app, the usual roots, the relay's own certificate (Let's Encrypt). An address after 0.8 to 1.4 s, all at use1-1; connected in 106 to 188 ms; the 50 KB each way take 1.0 to 1.2 s for every pairing, the released library with itself too. From a cloud machine through its proxy, which passes TLS on unopened: names were not looked up by DNS, and the time of a ping has the proxy's in it.

**Speed** (`speed.py`, 7 rounds, medians, relay alone), 16 MiB one way, ms:

| | HTTP | HTTPS |
|---|---:|---:|
| Blood to Blood | 73 | 100 |
| Blood to released | 66 | 82 |
| released to Blood | 84 | 110 |
| released to released | 87 | 111 |

**Size**: the road's test program with and without it, stripped: 1,065,728 bytes more by libllvm, 1,113,408 by clang.

**Bad networks** (`bad.py`, both devices' ways to the relay made bad by a front of this test, medians in seconds with least and most; every session came through whole, 98 of 98 on 0.0.23 and 16 of 16 on 0.0.25, where `lossy` and `hole` were not run):

| | Blood to Blood | Blood to released | released to Blood | released to released |
|---|---|---|---|---|
| far: 300 ms to the relay and back, 300 KB each way | 1.6 | 1.7 | 1.7 | 1.8 |
| slow: 1 Mbit/s, 150 KB | 1.5 | 1.5 | 1.4 | 1.5 |
| crawl: 64 kbit/s, 10 KB | 1.8 | 1.8 | 1.6 | 1.7 |
| lossy: 3 of 100 pieces stall 0.2 to 0.9 s, 300 KB | 13.1 (10.3 to 15.6) | 12.0 (9.2 to 15.7) | 11.9 (9.3 to 13.4) | 11.6 (10.4 to 15.3) |
| cut: reset every 1.5 to 4 s, 150 KB | 3.0 (2.8 to 3.6) | 3.3 (2.8 to 4.4) | 3.3 (2.8 to 4.7) | 3.8 (2.9 to 6.7) |
| hole: all connections silent for good, 100 KB | 18.5 | 24.4 | 25.5 | 19.5 |

**The silent connection, at several moments** (seconds from the silence until both sides have all; the row above has one moment alone, and there the difference between the pairs was chance):

| | Blood to Blood | Blood to released | released to Blood | released to released |
|---|---|---|---|---|
| before | 23.2 (21.9 to 25.6), 4 | 22.7 (21.1 to 24.5), 4 | 22.9 (20.2 to 25.1), 4 | |
| since | 17.2 (16.5 to 18.1), 4 | 22.5 (20.7 to 24.7), 12 | 20.5 (16.4 to 24.9), 12 | 21.4 (18.8 to 25.5), 12 |

All are back at the relay after 15.5 s. The rest is QUIC's: after such a time its probes are seconds apart. Ours are now told when the relay is back or the network changed, and ask at once (`Connection.way_changed`; iroh does it when the network changes, not when the relay is back). A released device gets our packets then and says nothing until its own next probe, seen in what passed the relay; that part we cannot shorten. So mixed pairs are level with two released devices, and two of ours are faster.

Measured again on 2026-12-30 with the silence at 0.3 to 1.0 s after the start: a mixed pair 18.0 to 25.9 s, median 23.2, 48 runs, none lost. **Tried and left out:** if our probes repeat the last acknowledgment, a mixed pair is back after 17.7 to 18.9 s, but 4 of 48 sessions were lost, all of them with the silence at the earliest moment: the late acknowledgment is a round trip of 15 s to the other side, and it may then wait for longer than the 30 s that a connection lives. A session that comes back late is better than one that does not.

A silent relay connection is found by the ping after 15 s, as iroh does it; the app can shorten that with `changed`. TCP's own losses are made as stalls, for this machine's kernel cannot drop packets.

**The app itself** (Linux, 0.0.23, no window, by `blood/ui_app/walk`; four real iroh-relays on this machine under the names of iroh's own, `pair.sh`):

| | |
|---|---|
| fast tests of the app with iroh in it, since main's cf20c3c7 is in | 785 of 785 |
| two of ours, iroh the only way | 185 of 185 lines |
| the same with no way at all | 133 went well, 52 not |

**The app and the released app's engine** (`released/pair.py`; vultisig/vulti at tag v26.9: its core, its Kotlin engine in a JVM with its own test's files and keys, its `vulti-net` with the change of `released.sh`). One is added to the other's vault, then two unlocks, each showing the code once, and in both a login made and changed on each side. The code goes over as the picture a person would scan.

| ways | runs | checks | carried by |
|---|---|---|---|
| iroh; tailcat's relay is gone | 24, half with the vault made by each | 360 of 360 | iroh, all 48 unlocks |
| both | 12, the same | 180 of 180 | iroh 11, tailcat 13 |
| tailcat; ours has no iroh | 8, the vault theirs | 112 of 112 | tailcat, all 16 |
| control: iroh wanted, ours has none | 1 | 12 fail | |

With main merged in, one run more of each of the first two rows for each vault: 60 of 60, and two of ours 185 of 185. The switch, turned off in a session that iroh carries (`switch`): the session goes on and what is changed on each side still comes over; the next start has no iroh. 13 of 13, one run.

With one relay process under all four names, about half of the runs over iroh failed: a connection came about and nothing followed. With four, as in the world, none in 24. The likely reason (READ, not traced) is that a relay gives a device's packets to its newest connection, and one device was there twice under two names. So earlier checks that used one relay under several names say less than they seem to. The released app's screens, its Swift engine, automatic sync between the two and any phone: not run.

**The private key** (`secrets.py`): 3 copies in memory while a node runs, whatever was dialled or lost; none after it has ended, in 3 of 3 runs. Before, 2 stayed. An array given to a call leaves a copy on the caller's stack, so `iroh_app.start` takes a slice. So does `Second.start`; the road itself was not measured.

## A connection without its stream

The fuzzer found it: the other side reset its stream and kept the connection. The app had lost the stream, and nobody ended the connection, which the heartbeat kept. The real iroh 1.7.0 did it 128 times to a node of ours, and after that nobody could connect.

**What the real one does** (READ iroh and vulti-net, RAN beside ours): iroh itself has no limit for such a connection. Its idle time is QUIC's 30 s, and its heartbeat of 5 s keeps that from ever running out. The end comes from vulti-net, whose `Conn` is the connection and the stream in one: the app's read fails, it lets go, and the connection is closed with code 0. Who opens no stream has 15 s.

**Ours now**: a connection whose stream has failed is closed with code 0 in the same turn, without a call from the app. The 15 s were there. And who only wants no more from us (STOP_SENDING) can go on speaking, as with the real one; before, that broke both halves.

| `app.py given_up` (`PEER`: `checks/net/iroh`, the real iroh) | to ours before | now | to the released library |
|---|---|---|---|
| 140 reset their stream, one after another, and stay | 128, then refused; none ended | all 140 ended | all 140 ended |
| then a good one | does not get in | gets in | gets in |
| we dial one that resets | kept | ended | ended |
| one that wants no more says 1,000 bytes | lost | come | come |
| a good one with nothing to say | stays until the app ends it | the same | the same |

`app.py`, all parts: 164 of 164. Four planted faults of this, all seen. The fuzzer's two inputs are green, its kept 1,127 and 69,000 new ones find nothing.

**Tailcat has not this fault.** There the connection is the stream, and the app keeps its handle until it ends it, whatever the other side does; one that nobody has accepted yet goes by itself. RAN (`parity.py reset`): 300 connections broken off over what they were sent, at a server with room for 256, then a good one: good with Go and Blood on either side.

## Strangers and the vault's own devices

Whoever knows a device's address can connect to it. 128 such strangers who said nothing kept every other out for 15 s, and could begin again.

**Now** the app says which devices are the vault's (those it would dial by itself), and their connections count for none of the strangers' limits. The key is known early enough: the relay names the sender of each packet, before any handshake, and QUIC's handshake then proves that key. So it holds for the places for handshakes too. Each device has 32 places of its own, so a faulty one takes none of another's. Strangers have at most 32 open streams for a code and 16 for automatic sync, of the 64 and the 32 that there are.

| `app.py crowd`: the real iroh as 140 strangers, the released library as the vault's device | strangers let in | another stranger | the vault's device |
|---|---|---|---|
| they say nothing | 128 | refused | in, 2 to 4 ms |
| they open a stream for a code | 32 | refused | in, 2 ms |
| they open one for automatic sync | 16 | refused | in, 2 ms |
| the first, before this | 128 | refused | refused |

- **Memory** for each stranger who says nothing: about 12 KB (private pages of the process, 128 at once), 1.5 MB for all.
- **The whole app** (`CROWD=... released/pair.py`): 128 strangers at our app's address while the released engine, a device of the vault, scans its code. Both open and sync, in 2 of 2 runs; with the app before this neither, in 2 of 2.
- A device that has left the vault is a stranger again. Four planted faults, all seen; `app.py` 176 of 176; bquic's own tests with one more 592 of 592.

**Not solved**: a new device that is just being added is a stranger, for nobody knows its key yet. Strangers can still keep it out by iroh, though not by the local network. The page (`iroh/page`) has no such rule.

## Not as iroh

- 128 connections at once from strangers, where iroh has no limit, and 15 s for one that says nothing, as in vulti-net. The vault's own devices stand outside of that (below).

- A lost relay that waits for its next attempt is dialled at once on `changed`; iroh waits, up to half a minute (READ, `sleep_backoff`).
- On `changed` iroh drops a relay connection at once if this device has lost the address it was made from. Ours asks, and notices within 0.5 to 5 s.
- No home answers: it is looked for again every 20 s, and at once when one is lost.
- The app's roots are the system's and Let's Encrypt's four, as for tailcat; iroh has Mozilla's built in. iOS: the system judges. **iOS, macOS, Windows, Android: not run.**

## Open

- No phone, and no real mobile network. No proxy, as in the released app: the road goes by tailcat there.
- `close` waits for a lookup or a connection that is under way: 1.5 s for each address, and as long as the resolver takes.

## What `iroh/server` had that this does not (READ, main at fbdc5ef3; dropped on 2026-12-30, last in e1ff0590)

1. **For a user of the app: nothing.** No app calls it, it uses no relay and finds nobody: its owner has to bring addresses, dials and the choice of protocol.
2. Its rules for automatic sync are the road's (a round each minute, 5 s for `hurry`, 32 sessions), written a second time; `road/auto` has them, for tailcat and iroh alike.
3. It can carry a code's session and automatic sync on one QUIC connection. The released app opens one for each, and so do we.
4. It tells a sender that its queue is full, so that it can try again. The road queues, and says only sent or over.
5. Of use later: it drives QUIC over a UDP socket of its own, a part of stage 2, but without finding or checking paths. Its tests of lost and reordered packets could be kept for that.
