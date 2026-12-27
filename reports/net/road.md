# The way to another device (`blood/net/road`)

2026-12-26. What `app.link.Link` (blood/ui_app/core/link.blood) stands on in a real app: the local network and tailcat behind one set of calls. An experiment; no
cryptographer has read any of it. RAN on Linux x86-64 with upstream's Blood 0.0.23, on loopback, with a relay of its own. **Nothing of it has run on a Mac.**

## Answer

- **The Blood app adds a device, unlocks by another one, and sets up, extends and renames a vault of three over real connections**, with nothing changed above its link:
  `pair.sh` 185 of 185 and `trio.sh` 169 of 169 lines, in each of four rounds: the local network alone, tailcat by the relay, tailcat by any path, both at once.
- The app has it since main `5c8e7405`, with the bell since `99f1747d`. Automatic sync since `9417aa09`, the relay map since `0e7f66da`. One patch waits: `road/late-lock.patch` ("Three vaults at once").
- **Automatic sync's connections are there too**: a locked Blood app finds an open one by itself and syncs, no code scanned: on the local network, through the relay and by direct paths, 26 of 26 lines each.
- Beside it: addresses of a tailnet (`addrs`). Not begun.

## The calls

`Road.open(Options)`, and `close` after the window. Between them, from the drawing thread, none waiting: `name`, `address`, `dial`, `send`, `next`, `over`, `way`, `keep`, with the meaning
`link.blood` gives them, and `identity`: the device's tailcat keys and relay, a SECRET text, once whenever there is something new to keep.

| `Options` | |
|---|---|
| `name` | the device's, and its Bonjour name |
| `kind`, `port` | `_vulti._tcp` and 47823; the experiment beside the real app has others |
| `map`, `reads_map` | the relay map's address; whether the caller reads it: then `map_wanted()` gives the address once each time it is needed, and what came goes to `map_read` within 8 s (`relay-choice.md`) |
| `identity` | what `identity()` gave last; empty, or not whole, makes a new one, and with it a new address. The Swift app's own form (`Tailcat.swift:487-508`): `private_key`, `preshared_key`, `region`, `region_map` |
| `local`, `tailcat` | both on; for tests |
| `area`, `roots`, `relay_only` | for tests alone: a relay of one's own |

`main` provides, besides what the app has: `std.sys.Threads.Live`, `libtailcat.Trust.System` (on iOS the app's own, `for-the-app.md`), and a `nearby.Nearby`: `here.Here` on Linux,
on macOS and iOS `nearby_apple.System` with `nearby_apple.Calls`, `nearby_apple.Sd.Live` and `std.os.Libc`. The layer over `Link` itself needs only `Net` and `Clock`.

**At the end of the program:** the "bye" is a `send`, so say it, then `close()`. What was sent has a second to leave.

## What it does, and where the Swift does it (`3f6bfc16`, `apple/Shared/Core/`)

| | |
|---|---|
| Listens and announces only while a code waits, and 5 s more | `HostServer.swift:5-8`. The 5 s are ours: a setup shows its second code right after the first |
| 47823 without reuse, else any port; IPv6 and IPv4 in one socket | `HostServer.swift:71-83, 107-128` |
| A connection says `hello` within 15 s, else it is closed; its `sid`, in any case of letters, finds the code; an unknown one gets `error` "unknown session" | `HostServer.swift:195-215` |
| A code is good once | `HostServer.swift:178` |
| At most 32 connections that have said nothing | ours |
| A guest asks every host it sees at once, but none named by 16 hex characters, and tries one it could not reach again after 0.5 s; 6 s to connect, 15 s for the answer, 30 s for all | `HostLocator.swift:77-88, 221-270` |
| tailcat dialled at the same time, its `hello` held for 1 s; 25 s, dialled again while more than 2 s are left | `HostLocator.swift:101-116`, `Tailcat.swift:36, 47` |
| **Two devices of one name**: one that says "unknown session" does not speak for the next of its name. Nor does one whose connection ended without a word. Any other refusal comes from a host that took the `hello`, and then nobody else of that name is asked | ours; Bonjour names pass from one device to another within seconds |
| The first `finish` wins, the other ways are cut | `HostLocator.swift:163-178` |
| All ways failed: the host's own refusal, if one came, is handed on, then `over` | `HostLocator.swift:180-190` |
| The address: up to 4 s, then a code without one; a server that did not start is started again for the next code | `HostServer.swift:84-100`, `Tailcat.swift:115` |
| Ended: what was sent leaves, up to 15 s | `Connection.swift`, `closeSoon` |

**Differs:** the addresses of one host are tried 0.3 s apart (the Swift leaves that to the system). After a stop the fixed port can be held by the kernel for a minute, and the next
code then has another; only a device that dials by a Tailscale address would notice, which is not built.

**Not looked into by the road:** anything sealed. It reads `t` and `sid` of the first plain frame, no more.

## Which way it goes

`way(sid)`: "local", "direct" or "relay", at most 0.25 s old; "" before there is a connection. **Both sides know it**, from their own path to the other device, and nobody is asked.
Tailscale's library tells only the side that dialed, so the Swift app has that side say it in its pings (`Connection.swift:251, 276`; docs/APP-PROTOCOL.md, "How a link goes"). For a Swift
device that accepted, the Blood app therefore has to **add `"direct": true` or `false` to each `ping` it sends as the guest, unless the way is "local", and send one at once when it
changes** (it does since `99f1747d`). What such a ping says to us can be passed over.

RAN: each way, asked at both ends; one host with a direct guest and a relayed one at the same time; a direct path whose network is taken away in the middle of a session (by the relay
after 0.2 s, no frame lost) and given back.

## Automatic sync

Port 47824 inside tailcat, any port on the local network (`AutoSync.swift`, `docs/APP-PROTOCOL.md`). The host speaks first there, so nobody can name the session before it begins: the
road makes a name up, and `send`, `next`, `over`, `way` and `keep` take it as any other.

| Call, never waiting | |
|---|---|
| `auto(host, guest, round, hurry, dial)` | what this device does now; the same words again change nothing. `host`: announced under 16 hex characters with `auto=1`, a new name for each `round`. `guest`: seeks hosts, and dials `dial`: (device, tailcat address, SECRET), those without a session |
| `met()` | a connection that is there, once: its name, whether this side hosts, the device that was dialled or 0. After it, `keep` has to have it |
| `done(sid, again)` | a guest is done with a host: look again after so many seconds, or, with `None`, not before it appears anew |
| `tried(id)` | "trying", "no answer" or "" |

| Times | |
|---|---|
| Dials after 1 s if the local network is on, else at once; then every 60 s, with `hurry` every 5; each 10 s | the 5 s are ours, so that `hurry` may stay true |
| The host's first frame within 10 s | |
| A host again after 5 s if nothing came from it, else 30 s, or as `done` says | |
| Let go if `met` did not give it out within 10 s; 32 at once | ours |
| None of it while a code is on screen | |

**The engine's to know, not the road's:** which device it is, whether a session to it is there already, which of two is left. A connection says nothing about who made it.

The app gives `dial` from the addresses the devices tell each other (`core/addresses.blood`, since `2aaadbf0`), so its automatic sync goes over tailcat too.

## The thread

One thread does it all, and one more has tailcat's server; each tailcat connection has two (`road/way.blood`). It looks every 5 ms while something moves, every 20 while a code is on
screen, every 40 with quiet sessions, every 100 with none. 

**The bell.** `Road.open_ringing` in place of `open` calls `road.Bell.ring(Options.bell)` from the road's thread whenever there is something to look at: a frame, an end, a way that
changed, an address or an identity that is there, and the end of the 4 s an address is waited for. It may ring once for several things and never by itself. `road.Bell.Pipe` writes a byte to
the file with that number, which is what `ui_shell`'s bell waits on. As there: be quiet first, then look, until nothing more is there. RAN: a caller that sleeps until the bell and
looks only then gets `hello`, `finish`, 20 frames (within 42 ms each, also after two quiet seconds) and the end; 4 s without anything are silent. The app does so since `99f1747d`; no window has
waited on it.

## Ran

| | |
|---|---|
| `checks/net/road/road.py`, both back ends | 124 of 124, 17 of 17 parts (one back end since the last line was added) |
| of it: with Tailscale's own library | its client to the road, the road to its server |
| Broken copies, `broken.py` | 45 of 45 caught, an unbroken one not; 2 more since, caught |
| The app, `checks/net/road/app.sh` | `l`, `tr`, `t`, `lt`: 354 of 354 lines each, 0 failed, and automatic sync 26 of 26 each (main `2aaadbf0`). With both ways switched off 55 lines of `pair.sh` fail, so it was the network |

Found by these and mended: a `dial` right after a `keep` that did not know it was dropped (0 of 8, now 8 of 8); at the end of the program tailcat's server went before the last frames did.

A code has no picture until the address is known, some 0.1 s after the start of the app here: the scripted walks were quicker than that in one round of four, so with the patch a walk waits
for it. 9 of 9 rounds of `tr` since.

**Not run:** a Mac, `nearby_apple` under it, two machines, a relay far away, a Swift app on the other side, sleep, a network that changes during a session, days of use. Nobody has
looked for secrets left in its memory: frames are sealed but for the plain ones, the address and identity are wiped where this code holds them, the copies below it are not checked.

## Three vaults at once (the Mac, entry 29)

Nine programs on one network, three of each name. Two faults and a script that raced:

| | Cause | State |
|---|---|---|
| The unlock hung, "The other device stopped" | here: a host that refused the code counted as asked by its **name**, so the next device of that name was never asked. A found it | mended. Three trios at once: 2 of 18 hung before, 0 of 18 after; `road.py heirs` fails before |
| "Connection lost" over a vault that had opened | the app: the other device locked while this one was still opening, the link could not say its first word, and that failed the whole unlock | `road/late-lock.patch`, for A: mend and test (fails before) |
| "Not linked" | the scripts lock a second after their own check, whatever the other side does | A's: each side waits for the other |

The second is seen with a road that answers up to 1.5 s late, not at its usual speed here.

The Mac's run of all this: `road/mac.md`, with `checks/net/road/app-mac.sh`.
