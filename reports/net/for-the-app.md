# Using blood/net from the Blood app

2026-12-26. For whoever puts `blood/net` behind `app.link.Link` (screen group C). An experiment; no cryptographer has read it. RAN: on Linux x86-64, upstream's Blood 0.0.23. **Nothing of this page has run on macOS**; it compiles for macos-arm64 up to the link.

## Answer

- **Leave out the C, not the engine.** `libtailcat.Net` (`blood/net/libtailcat/direct.blood`) has the calls as Blood functions. A program that uses it links nothing of `tc.c`: threads are std's, and what C kept lies in the `Net`.
- With it the app has, without doing anything: the relay's certificate checked by the system's roots, the relay choice, joining the relay again, direct paths, moving to another network, and room for 256 callers.
- **What is left for the app** is below: keeping three values, threads that wait, frames, Bonjour's sockets, and which way goes first.
- **A worked example that ran:** `blood/net/road/way.blood` (frames, two queues, a main loop that never waits) and `checks/net/direct/main.blood` (a server and a client). Take `way.blood` as it is, or as a pattern.

Do not build on `tailcat.Node`, `secure` and `derp` directly. That is possible (`tailcat/tool.blood` does), but then all of the second table is yours.

## Dependencies

`libtailcat` and `bonjour`, each by path, with `allow_ffi: true`. `libtailcat` brings its own: `tailcat`, `secure`, `relaymap`, `disco`, `tcaddr`, `tcp6`, `tls`, `derp`, `nacl`, `wireguard`, `blood/xchacha`, `blood/mlkem`, and upstream's `cbor` (by hash, from the package store).
**Its `tls` is a patched copy of upstream's under the same name.** Beside upstream's own `tls` it does not build: see "HTTPS in the same app". The members of a workspace that builds: `checks/net/direct/build.sh`.

`main` provides `std.sys.Host`, `std.sys.Threads.Live` and `libtailcat.Trust.System`. A function that can start a thread of the library `needs` `std.sys.{Net, Poll, Clock, Random, Dns, TlsRoots, Fs, Threads}` **and `libtailcat.Trust`** (new since 05974906); the others `Clock` and `Random`.

## HTTPS in the same app

For a download or a breach check by upstream's `http`. Tried:

- **Two packages named `tls`: refused at once**, "package `tls` is claimed by both blood/net/tls/package.blood and pkg/tls/package.blood".
- **One for both, ours, works.** Workspace members: `blood/net/tls` and upstream's `pkg/http`, `pkg/tls/io`, `pkg/html`, `pkg/schedule` (and `pkg/verify` for their tests), at v0.0.23, **without upstream's `pkg/tls`**. Ours is upstream's with additions that are off unless asked for.
- RAN: one program with `libtailcat.Net` and `http.Client.execute`: a GET over HTTPS to a local server, status 200 with its root, refused (`UnknownIssuer`) with another. Upstream's own tests over our `tls`: `http` 1,210 of 1,210, `tls.io` 40 of 40.
- `http` refuses private addresses unless `allow_private_ips`, and does not look at `SSL_CERT_FILE`: for a test provide a `TlsRoots` layer.

**For the app there is now `blood/net/road`** (`road.md`): the calls of `app.link.Link` over both ways, with threads, racing and time limits in it. What follows is what lies under it.

## What does not fit yet in `blood/ui_app` (read at f73c8c6e)

`core/link.blood`, `core/pair.blood`, `core/setup.blood` and `flow.blood` over the stand-in, against the Swift and this page. READ, but for the first row.
What fits as it is: frames as JSON up to 1 MiB, in order; the sealing; `sid`; the parts of a log (512 KiB, some 932,000 bytes on the wire); no `raw`, `pack` or `sketch`
offered, so a Swift device sends the JSON form; `Link` is used on the main thread alone, so its layer may have a state.

| | What is missing | Proposal |
|---|---|---|
| **1 Building** (RAN) | Two packages' worth of `xchacha` in one workspace are refused; with the toolkit in the program, `libtailcat`'s calls for C are linked too and ask for its C half; `cbor` wants a lock | `for-the-app/workspace.patch`, for `workspace.sh` and `package.blood`: see "In one program with the app" |
| **2 The way there** | `Link` never hears whom to dial: `answer_code` reads the code and its name from `split_qr` and leaves the third field, the address | `Link.dial(sid, address)` before the `hello`; empty: Bonjour alone |
| **3 The host's address** | `App.offer` and `pair.offer` make the code with `vb_mac_qr_with_vault` | `Link.address()`, and `vb_mac_qr_with_tailcat` when there is one. The app waits up to 4 s for it, without holding the window: a step of its own before the code shows |
| **4 Which sessions are there** | Nothing tells `Link` that a code is on screen, nor that a run ended (`Channel.end` has no `Link`). So it cannot know when to advertise, which `hello` to take, or when to hang up | One call at the end of `work`: `Link.keep(all)`, the `sid`s still in use and which of them wait for a `hello`. What is not in it is hung up, after what was sent has gone. No other signature changes |
| **5 A lost connection** | `next` has "nothing yet" and nothing else. A dial that fails and a peer that goes away leave "Finding ..." for ever | `Link.over(sid)`, asked in `Channel.next` when nothing has come: then "Connection closed" |
| **6 Several ways at once** | A host answers one `hello`; a guest sends one `hello` over each way, and an `error` from one way is no end while another is open | All of it in the layer: it reads the plain first frames itself (`hello`, `finish`, `error`), as `HostLocator.connect` and `HostServer.serve`: 15 s for each answer, "unknown session" for a `sid` that is not waiting, the `hello` over tailcat held for 1 s |
| **7 Silence** | No `ping`, neither sent nor missed. **A Swift device ends the link after 50 s without a frame**, and here a peer that vanished stays "linked" | In `flow.blood`, while `Linked`: a `ping` after 20 s without sending, the end after 50 s without hearing |
| **8 Quitting** | `end_app` puts the flow with those to be told, and no `work` comes after it: no "bye" | After the window: hang up all, wait at most a second for `Over`, then close the server and the `Net` |
| **9 Speed** | The window looks every 100 ms while it waits. Each answer costs up to that, and a setup has a dozen | 15 ms while a run is on (not while only linked), or better a wake of the toolkit's from the reading thread |
| **10 Unknown messages** | `want` and `Setup.take` end the run on a `t` they do not know, and `Channel.next` on a plain frame that is not `s`; the protocol passes over both | Pass over an unknown `t`; keep the end for a known one out of turn |
| Later | `tc` and `tcs` are neither sent nor read; those a vault already has are kept (`stored.blood`). Without them scanning a code still works, since the code has the address; automatic sync does not | with automatic sync |

Rows 1 to 6 are needed for the first connection, 7 for a link that lasts. The layer's `needs` are the long list under "Dependencies", and `main` provides it.

### In one program with the app

`for-the-app/workspace.patch` (17 lines more, 3 fewer; nothing in the core or the packages changes). RAN on Linux with vultisig/blood at both pins, `8a542c6b` and `a867a941`, each with its own std:

- The whole core, `ui`, `ui_shell`, `libtailcat`, `bonjour` and that std build into one program, with the package `blood/xchacha` in place of the core's copy. `workspace.sh` compares the two and stops if they ever differ. Nothing is fetched.
- That program ran the network's checks beside Tailscale's library: `direct.py` 33 of 33. For this it had `checks/net/direct` in it, which the patch does not bring.
- The app's own checks, the same with the patch as without: tests 105 of 105 (the patch alone), `walk.sh` 487 lines good and the same 3 not (the program above). `pair.sh` 185 of 185 with the program above; not run without.
- Size: 8.06 MB without, 9.57 MB with the network used.
- **Only a build shows the second fault**: `blood check` passes without the third part of the patch, and the link fails.
- macOS: not built here, with or without the patch: the toolkit's C files want Apple's headers.

## The calls

`Net` is a number that can be copied to any thread, and so are servers, clients, listeners, connections and tokens. A closed one is refused, never a trap. Errors are `libtailcat.Bad { code, text }`, with `TIMEOUT`, `CLOSED`, `CANCELLED`, `EOF`, `FAILURE`, `INVALID`; the text never holds an address or a key.

| Call | Waits? | |
|---|---|---|
| `Net.new(Options {})`, once; `n.close()` last | no; `close` for a name lookup still under way | `Options.roots`, `relay_only`: tests |
| `n.network_changed()`, whenever the system says that the network may have changed; `road.Options.changes` does it for the road | no | without it every client and server looks every 5 s |
| `n.keys()` | no | the device's identity, once in its life. **SECRET** |
| `n.token(ms)`, `n.cancel(t)` | no | cancels whatever waits with it. 0 in place of a token: no limit |
| `n.nearest(config, kept, t)` | **seconds** (up to 5 without a sign from the map, 4 from a relay) | a started server and `{"region","region_map","why","kept_ms","near_ms"}`: `tailcat_nearest.h`, `relay-choice.md` |
| `n.server(config)`, `n.start(s)` | no | the same with a region given: for tests |
| `n.listen(s, port)` | no | 47823: codes, the guest speaks first. 47824: automatic sync, the host first |
| `n.accept(l, t)` | **until someone calls** | |
| `n.client(address)`, `n.dial(c, port, t)` | `dial`: **2 s at 300 ms to the relay**; 10 s if nobody answers, then `TIMEOUT` | one client can dial again, sooner |
| `n.read(c, t, mut into)`, `n.write(c, t, data)`, `n.finish(c)` | `read` **until something comes**, `write` **while the other side does not read** (1 MiB fits) | one reader and one writer at a time may be inside |
| `n.info(h)` | no | a server's `address` (**SECRET**), and `relay_error` while its relay is refused |
| `n.route(c, t)` | **a round trip** | `endpoint` empty: by the relay; else direct. Only the side that dialed can ask |
| `n.end(h)` | a moment; a server or client also for its thread, and that may be in a name lookup | any of them. Calls that wait on it return with `CLOSED` |

`config`: `{"key":"privkey:...","preshared_key":"psk:..."}`, and `derp_map_url` where the map is not tailcat's own. `kept`: `{"region":...,"region_map":...}` or empty.

## Threads

- **Never call one that waits from the thread that draws**, nor from the two `app.Worker` threads: an `accept` or `read` would keep one for good. They need threads of their own: `std.sys.Thread.spawn`, linear, to be joined.
- `spawn` takes a closure that captures nothing. Give it a tuple: `Thread.spawn((net, sink, conn), ...) { move a => ... }`. What it uses of services has to be `shareable` and without state, so not `app.link.Link` or `app.device.Files`: hand over values and queues.
- **The pattern** (`way.blood`): each connection has a queue in, a queue out (`std.sync.Channel`) and two threads. `Way.call(net, address, port)` or `Way.answer(net, conn)`; then, in each turn, `w.next()` until it gives none, `w.send(frame)`, `w.hang_up(net, now)`; `w.close()` once `w.done()`. None of these waits. RAN: at most 4 ms a turn with 300 frames of 20 kB, most of it comparing them.
- **Accepting**: one thread for each listener, which puts connection numbers into a queue (`main.blood`, `taker`).
- **Counts**: a server or client has one thread of its own, a `Way` two more. A `Way` that dials has a client, so three.
- `app.link.Link` as it is now (`send`, `next` by session and frame number) fits over it: a layer with the open `Way`s, `next` from the queue. Its frames come in order, so the number is only checked.

## Stopping

1. `w.hang_up(net, false)`: what was sent still goes, the other side sees the end. `true`: at once.
2. Go on taking `next()` until `Over`. A side that never ends its own half holds the `Way`: after some seconds `hang_up(net, true)`.
3. `w.close()` joins its thread and wipes the frames nobody took.
4. Listeners: `net.end(l)`, then join the thread that accepted.
5. `net.end(server)`, then `net.close()`. In this order. The other side is not told that a server went; it notices by silence.

Lock: end the connections of the vault. The server may stay up, as in the Swift app (it runs while the app does). Sleep and a new network: nothing to do; the library looks every 5 s and joins again, connections live on. What waited longer than 5 minutes is given up.

## To be wiped

| | Where |
|---|---|
| `keys()`'s text, the `config` made of it | by you, `std.text.zeroize`, right after the call. **Texts up to 23 bytes lie inside the value: a `defer` on a copy does not reach the original** |
| the address, a peer's or one's own | by you. Whoever has it can reach this device's port. Not in a log, not on screen but in a code |
| frames | `Way` wipes what it sent and what nobody took; a `Frame` you were given is yours |
| inside the library | keys are wiped when a server or client ends. Not checked: copies the compiler leaves, and frames in the TCP buffers, which are not wiped (they are sealed by the core already) |

## What the C layer did, and who does it now

| | With `Net` | If you go under it |
|---|---|---|
| Threads | std's | yours |
| **Who judges the relay's certificate** | the system's roots, Let's Encrypt's four beside them (decision 33). On iOS the app's layer, see below | `secure.Channel.shared`, or `judged` and its `question` and `verdict`; never `insecure` |
| Reading the roots once, 5 minutes long, again after a refusal (0.1 s on a Mac each) | in the `Net` | yours |
| **Relay choice** | `nearest`. **Give `"derp_map": ""` and read the map yourself when it says `map wanted`** (`relay-choice.md`): tailcat's own map cannot be read by the library. **The app keeps `region` and `region_map` with the keys whenever `why` is not `"kept"`**, and gives them back at the next start. Without that the address changes | `relaymap.Choice`, `candidates`, `Probe`, `Fetch`, and all sockets |
| **Joining again** | done: after a loss, after 2 minutes of silence, with growing waits, another relay of the region | `Node.lost`, `rejoin_at`, `rejoin`, `hurry` |
| **Direct paths** | done (UDP, STUN, disco). `route` says which way it goes | `Node.local`, `datagram`, `outgoing`, one UDP socket |
| Time to connect | done: DERP fast start | `Channel.relay_key`, `Node.hurry` before anything is sent |
| A dial that is given up is tried again | **no, as in C**: the Swift app dials again while more than 2 s of its time are left (`retryLeft`) | the same |

## iOS: Apple judges the relay (decision 29)

macOS and Linux: `Trust.System`, nothing to do. An iPhone is a macOS to Blood, but tells no roots: with `Trust.System` the built-in ones of Let's Encrypt
are all there is there, and Apple is not asked. So the app provides a layer, `AskApple` in `ios/ui_shell/entry.blood`, over `ui_shell.judge` (Security's C functions, as `ChainJudge.swift`).

- It is asked on a thread of its own, and may wait. After 8 s without an answer the connection is given up; a later yes counts for nothing. At most 8 wait at once.
- A yes is for this connection's chain and host alone; nothing is kept. Before it nothing but the first words of TLS goes out.
- The layer must be **without state** (it runs on many threads); what it needs goes by services that are `shareable`.
- **Say yes to nothing Apple has not judged**: no pins, no exceptions, and no when in doubt.
- **Open, for the iOS step: this covers the relay only.** The app's other HTTPS requests (upstream's `http`: the Help download, the breach check) do not
  pass Apple's judge; they go by the roots `TlsRoots` gives. Before an iOS app makes one, it has to be decided how they are judged; decision 29 speaks of the relay.
- RAN on Linux with a stand-in judge: tailcat 9 of 9 on both back ends (`live.sh ... trust WAY`); iroh `app.py ... judged`, 18 of 18. That one found that iroh's port never asked about
  the relay it measures, so with a judge it had no home and no address; mended. `ui_shell.judge` over stand-ins for Apple's functions: `checks/apple-judge/run.sh`, 12 of 12.
- The iPhone app compiles for ios-arm64 with it, with four functions of the fork's std stood in for, up to Apple's `libtool`. **Not run with Apple's judge, on an iPhone, a simulator or a Mac.**

## What is the app's in any case (docs/APP-PROTOCOL.md)

- **Frames**: 4 bytes of length, big-endian, at most 1 MiB: in `Way`. The pinned session inside them does all the pinning; nothing is trusted because it came by tailcat or was found by Bonjour.
- **Which way first**: after a scan both at once. The `hello` over tailcat waits until 1 s after the start, or until the local search has ended; whoever brings the host's `finish` first is the session, the others are closed. That dial has 25 s, all others 10. Automatic sync dials 1 s after browsing begins, then every 60 s.
- **A code waits up to 4 s** for the server's address (`Tailcat.hostWait`), then goes out without it.
- **An address with an iroh part** (`vn`, from the Swift app) can be given to `Net.client` as it is: that part is passed over (RAN).
- `tc`, `tcs`, `tc_at`: who has which address since when, and "a newer one replaces it".

## Bonjour

`bonjour.responder.Responder` (to be found) and `bonjour.browser.Browser` (to look) have no socket, clock or thread. `bonjour/tool.blood` is the loop around them, 40 lines each: copy it into a thread of its own for each.

- Loop: `poll(now)`, send all; wait on the socket until `next()`; `receive` all. To be stoppable, wait at most some 250 ms and look at a flag, or use a `Poller.waker`.
- **Stop a responder with `r.stop()` and send what it gives**: the goodbye. Without it others show the device for up to 75 minutes.
- Names: `bonjour.vulti`: `SERVICE`, `auto_txt()`, `is_sync_host`, `is_code_host`, `address`. A name can be taken; `r.label()` is the one in use. What comes from the network is any bytes: show it as text only through `from_utf8_lossy`.
- `live.open(address)` takes **one** IPv4 address of this device: `std.sys.Net.local_addrs()`, one responder and one browser for each. When the addresses change, stop and begin anew; nobody tells you. No IPv6.
- The TCP side is std's: `std.sys.Net.listen`, 47823 if it is free **without port reuse**, else any port, and the one it got into the `Advert`. `accept`, `read` and `write` wait like tailcat's: threads again. `way.blood` reads and writes by `Net`; for a socket its two loops are the same with other calls.
- **On a Mac (from memory, not tried):** the system's own responder holds port 5353, shared by `SO_REUSEPORT` as JmDNS does it; the app needs `NSLocalNetworkUsageDescription` and `NSBonjourServices`, in a sandbox `network.client` and `network.server`, and macOS 15 asks the user. It works there, but for one fault, mended and not yet seen there again; and whether an app on Apple's systems should use the system's Bonjour instead is open: `bonjour.md`, "Which Bonjour". If it fails, a small Swift shim over `NWBrowser` and `NWListener` takes its place (decision 38), and `app.link` should not know which of the two it has.

## Tests on Linux

| | |
|---|---|
| Windowless tests of the screens | stay on `app.link.Wire` and `Shelf`: no network, no time |
| **Bonjour stand-in** | none is needed: multicast works on 127.0.0.1. `checks/net/tailcat-peer/loopback.sh CMD` runs CMD in a network of its own (root). Two programs under **one** such call find each other: RAN, `bonjour advertise 127.0.0.1 "My Mac" hostb 47823 3` beside `browse 127.0.0.1 5` |
| **Test relay** | Tailscale's own DERP server on 127.0.0.1 with a certificate of its own: `tailcat-peer serve -file real.json` (Go; `checks/net/tailcat-peer/README.md`). `real.json` has `derp_tls_port` and `derp_tls_cert`. Give the certificate as `Options.roots`, and this region to `n.server`: `{"RegionID":900,"Nodes":[{"Name":"a","RegionID":900,"HostName":"127.0.0.1","IPv4":"127.0.0.1","IPv6":"none","STUNPort":-1,"DERPPort":PORT}]}` |
| All of it at once | `checks/net/libtailcat/live.sh GO.so GO.so PEER SCRATCH direct WAY` starts the relay and runs `checks/net/direct/direct.py`. `GO.so` and `PEER` need Go and tailcat's modules, whose download the coordinator allowed for the networking session: **ask before you fetch them in yours** |
| **Your own program** beside Tailscale's library | `checks/net/direct/between.sh GO.so PEER SCRATCH HOST_COMMAND GUEST_COMMAND`: four runs, by the relay and directly, and with Go's client and server between the two sides. What the commands get is at its top. The networking session runs it; it needs no Go in yours |
| A relay far away | `checks/net/libtailcat/far.py` has the proxy that delays |
| A map and several relays | `checks/net/libtailcat/nearest.py`: TLS servers on 127.0.0.x:443 with set times |
| Public relays | not from tests. Test keys, once, by the Mac (decision 25) |

**What ran for this page**: `direct.py`, both back ends, 33 of 33: the example to itself, from Go's client, to Go's server; direct and by the relay alone; 607 frames up to 1 MiB, six callers at once, a frame that is too long, nobody there (told after 10 s), 60 dials hung up halfway (over within 9 ms), a connection hung up while the other side holds it, a dial to nobody hung up (2 to 4 ms), the route told both ways, an address with an iroh part. `nearest` from Blood against the map server: 1 of 1 each. `between.sh` with `way`: 4 of 4. Broken copies of `direct.blood` and `way.blood` (`broken.py`): 22 of 22 caught, an unbroken one not; six got through at first, and each brought a check. **Not done**: memory and threads over days; a trap inside a thread, which in a program ends the program.

## Order for the Mac

1. Build `checks/net/direct` there (`build.sh OUT`, any 0.0.23) and run `way serve` and `way call` beside each other with a region of the public map: roots from the keychain, sockets, std's threads. Two dials are enough.
2. `checks/net/bonjour/mac.sh`: Blood's Bonjour beside Apple's (`bonjour.md`, "For the Mac's queue").
3. Then the app.
