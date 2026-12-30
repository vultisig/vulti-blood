# Review of the networking, 30 December

Reviewed: `caa6e5bd..c513f7a1` in `blood/net`, `checks/net`, `reports/net`: 66 commits, some 40 new files of iroh (4,861 lines, tests in `node` included), 5 changed places outside them. RUN = run here for this review, on Linux x86-64, loopback alone; READ = read in source. Code changed on main by this review: none.

## In short

- **Nothing that was there is broken, and no cryptography was touched** (RUN, and READ from the diff). No file of `tls`, `secure`, `iroh/quic`, `iroh/link`, tailcat, WireGuard, DERP or the relay's client has changed; in `iroh/relay` two files are new. The one old file of `blood/net` that changed is `road/auto.blood`.
- **iroh is not back in the apps, by any port.** Decision 66 is as open as it was. The new layers stand by themselves: no app, no road and no other package uses them.
- The new code is careful about tickets, races and shutdown, and its tests ran green here too. But they run it against stand-ins, and it has faults that a real network would show at once.

## Findings, the most severe first

**1. The app has no iroh, and the new layers do not join up to one.** READ, by search over the whole tree.
Nothing implements `road.second.Second`, the 15 calls that `reports/net/iroh-back/road.patch` wants; that patch is not applied. `key`, `start` and `address` do not exist at all (`checks/net/iroh/node-contract.py` leaves two of them out by name and `address` has only a test's stand-in). Outside `iroh/relay` and `iroh/link` nothing uses the relay's client, the link with its TLS, the raw keys, `vulti/qr/1` and `vulti/sync/1`, or vulti-net's first byte `0x56`. So no new code can reach a real iroh, and none was tried against one. `node.md` says as much in its scope; the commit titles ("Exercise both established app sessions over real UDP loopback") sound like more.

**2. What was written just before the end is lost.** RUN, red. `node/io.blood:20` `app_finish`, `stream/app.blood` `finish(id, _ns)`, `stream/owner.blood` `discard`.
`Second.finish` promises "what was written goes out". The released `close_write` waits until the other side has it all, 5 seconds at most (`vulti-net/src/lib.rs`), so that a close right after loses nothing. Here `finish` only puts a mark in a queue and comes back; the 5 seconds it is given are not used; `end` right after throws the queue away. Test: write 3 bytes, finish, end, then let the worker run. Expected `[1, 2, 3]` and one FIN; the connection was given nothing. Without the `end` it gets all. `FrameSession.done` has the same gap: it is true once the FIN is asked for, and `close` then drops what is left; `node.md` 1443 warns of it, but there is no call by which an owner could know when it is safe.

**3. One datagram that cannot be sent ends every connection of the node.** RUN by their own test, which expects it; READ. `datagram/io.blood` `write_batch`, `datagram/driver.blood` `after_send`, `server/server.blood` `step`, `client.blood` `step`.
Any error of `send_to` but "would block" becomes a fault, and a fault aborts the node: all peers, all waiting calls. On a real device a send fails in passing whenever Wi-Fi goes, a route is missing or one peer's address is of a family that is not there. iroh writes such an error to its log and goes on (`noq-udp`, `unix.rs:225`), and says there that "too large" is to be expected of its probes for a larger packet; bquic makes such probes too. `checks/net/iroh/tool` goes on as well. The test "a failed UDP send releases an app writer stalled behind a full queue" fixes the wrong behaviour in place. An error on receiving is handled the same way; on Windows an unreachable peer is known to cause one (not tried).

**4. The home relay jumps about.** RUN, red. `relay/home.blood:147` `best`.
iroh keeps the home it has unless another is better by a third, and judges by the best time of the last 5 minutes (`iroh/src/net_report.rs:749`). Here each round stands alone. Test: relays at 50 and 60 ms, then at 51 and 50 ms: iroh stays, ours moves. Each move changes the address that this device gives out. `home.md` says "no claim of exact upstream ranking"; the bar is to do as the released app does.

**5. The queues cost nearly as much as QUIC itself.** RUN. `node/outbox.blood`: a `VecDeque<u8>` that is filled, read and emptied byte by byte.
64 MiB through a pump on one thread, with no socket and no QUIC, 0.0.25, release: 230 to 580 MB/s out and 300 to 610 MB/s in, by the size of the pieces. For 16 MiB there and back that comes to some 60 ms or more of processor on each side (worked out, not run in one piece), where the whole Blood program without them takes 77 ms. No speed was measured by the author (`node.md:145` says so). Buffers of `Bytes`, handed over and not copied by the byte, would take most of it away. Each change of a queue also makes a new shared flag and wakes everyone who waits, whichever stream it was for (READ).

**6. The rules of automatic sync now exist twice.** READ. `server/retry.blood` and `server/sync_sessions.blood` (358 lines) against `road/auto.blood`: the same 10 s, 15 s, 5 s, 30 s, 6 s, the round of a minute, the 86,400. The road was made to take iroh as a second way under the rules it has; `iroh-back.md` says so, and its patch does it. With `server/` in use there would be two owners of sync, to be kept alike by hand. Likewise `stream/frames.blood` beside `road/pipe.blood` for the frames. **I would drop `retry`, `sync_sessions`, `established`, `session` and the frame files, and bring what is left behind the 15 calls.**

**7. The iroh parsers are in no fuzzer.** READ. `checks/fuzz/net` has 16 targets and none for QUIC packets and frames, the relay's frames, the WebSocket, or the new `relay/ping.blood`. That gap is older than these commits, and mine: stage 1 owes the harness.

**8. Four of 18 planted faults were missed by their tests.** RUN, `node`, `stream`, `server` and `datagram`:

| Missed | Where |
|---|---|
| two writers on one stream mix their pieces | `outbox.blood` `reserve_writer`; missed by all three suites |
| a stream is taken in on a closed connection | `stream.blood` `incoming_path` |
| more peers than there are slots | `runner.blood` `run_routed` |
| datagrams that would block count as sent | `io.blood` `write_batch` |

The author's own broken copies are 7, all of `node.blood`; `stream`, `server` and `datagram` had none.

## The change to the road

`road/auto.blood`: while a code is on the screen, a device that only dials (`guest` without `host`) now does. It is right (READ): `ui_app/core/auto.blood` asks for that only to tell the vault's other devices to scan, and the released app sends the same on connections of its own while its ordinary sync waits (`AutoSyncModel.swift` 109 and 126). Before, that message did not go out by itself. Covered by one test of the condition; `road.py` has no part for it.

## Green before, green now (all RUN)

| Check | Now | Before |
|---|---:|---:|
| `bquic`, 0.0.23 and 0.0.25 | 589 of 589, both | 589 |
| relay's client, link | 32 (12 new), 4 | 20, 4 |
| `tls` with its verify package | 406 of 406, both | not recorded by me |
| real iroh 1.7.0: UDP; relay; relay by HTTPS; relay lost | 7, 8, 12, 12 | the same |
| the same three by 0.0.25 (without the lost relay) | 7, 8, 12 | not run |
| TLS exporter with rustls and Go | 24 of 24 | 24 |
| broken copies of stage 1 | 68 of 68 | 68 |
| `blood/net` in one workspace, 0.0.23 and 0.0.25 | 229 of 229, both | 228 |
| Go's tailcat v0.8.0: `live.sh`; `live.py`; `same.py` | 7; 60; 494 of 494 calls | same |
| `road.py`, 19 parts | 137 of 137 | 137 |
| fuzz corpora of `net`, replayed | 16 targets, 21,480 inputs, 0 stopped | clean |
| the new layers' own: node, stream, loopback, all together | 44, 38, 40, 105 | new |
| datagram, home, ping, relay vectors, wire, endpoint | 4, 5, 8, 3, 35, 1 + 1 + 1, packets 4 | new |

Red now that was green: nothing. Tests weakened, removed or skipped: none found in this area.

**Speed** (RUN alone on the machine, 11 rounds, medians; in brackets 27 December): 16 MiB there and back, Blood to Blood, UDP 57.5 ms (57.4), relay 98 (103), HTTPS 139 (146); iroh to iroh 101 (108), 206 (195), 237 (292). Connecting by HTTPS 2.0 ms against iroh's 1.9, within the spread. Processor within 5%. A first run beside other work was slower for all and does not count.

**Size** (RUN, 0.0.23, stripped): iroh adds 1,020,816 bytes with libllvm (957,576) and 1,047,424 with clang (984,832). The 63,000 more are my own work after the first measurement: coming back to the relay, the link, the login, the timers. The new layers are not in it and add nothing to an app, as none has them; what they would add is not measured.

## Documents

- `reports/net/iroh/node.md`: every count I tried came out the same. It is honest about its limits, but 1,660 lines of a diary; what is the state today has to be put together from 40 sections.
- `reports/net/iroh/stage-1.md` was not brought up to date: it still says that the calls are not begun. Of the 15, `open`, `close`, `changed`, `stopper`, `cancel` and `end` are there; `dial`, `accept`, `read`, `write`, `finish` and `is_direct` work over a stand-in; `key`, `start` and `address` are missing.
- "patched 0.0.25" there is the fork's compiler at f81cf33e. I ran on upstream's 0.0.25, with the fork's `verify`.

## What is worth keeping

`node/node.blood` and `handles.blood`: tickets that cannot be mistaken for a later one, waiting without holding a lock, shutdown that brings everyone back. `datagram/` with finding 3 mended. `relay/ping.blood`. `relay/home.blood` with iroh's rule. Missing between them and an app: identity and start, the link to the relay, the choice of the home by real probes, protocol names and first byte, several connections over one relay, and the road's patch.

## NOT checked

A Mac, iOS, Android, Windows, Linux arm64. The fork's own compiler. Loss and delay; a public relay; a proxy; two hours idle. Secrets in freed memory, the exporter's among them, and constant time. `verification/network` and the proofs of 9da2ec72. Go's library in two homes (`homes.sh`), `parity.py`, and the older broken copies of tailcat, road and secure. Whether the app uses the road well beyond the one change. Threads under a race checker.

## The two red tests

`relay/`: `refresh` two https relays, ping 50 and 60 ms, `finish`; `refresh`, 51 and 50 ms, `finish`; `best()` should be the first still.
`stream/`, in the workspace of `checks/net/iroh/stream/run.sh`: `Hub.open`, `iroh_node.start(2)`, `app_attach`, a synthetic peer with `routes.incoming`, `app_accept`, `app_write([1, 2, 3])`, `app_finish`, `app_end`, `Driver.drive`: the connection's `sent` should be `[1, 2, 3]` with one finish; it is empty. No branch with mends: 2, 3 and 4 want a decision on the design first.
