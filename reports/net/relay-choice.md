# Which relay to use: the app's rules, in Blood

2026-12-26, Linux x86-64, upstream's Blood 0.0.23. **An experiment: nothing here ships.** RAN = seen in a run here, READ = read in source. App sources at vulti 3f6bfc16.

**Done here:** one call, `tc_server_start_nearest`, starts a server on the relay the app's Swift would choose and tells which and why, so the app only keeps a region. **The Mac has run it** (`../handoff/mac/relay-again.md`): the first Swift patch compiled, and on public relays New York (306 ms) was left for Tokyo (151 ms) and Tokyo kept. **It found that the library cannot read tailcat's own map**; mended here since, see the next part. That mend, and the Swift for it, have **not been on a Mac**. Not run: iOS.

RAN here with the lines for the app, on main since `0e7f66da` (then on dc9f2403): the app with tailcat's own map address and nothing kept reads the map (a file in the folder that stands in for the web), and a second device joins through the relay; pair 185, trio 169, automatic sync 26 lines, 0 failed, by `lt`, `tr` and `l`. The Mac half compiles.

## The map is the app's to read

`tailcat.dev` speaks TLS 1.2 and no 1.3 (RAN here with openssl, once each: 1.2 answers, 1.3 is broken off); the library speaks 1.3 alone, and a second TLS for one public file is not worth its risk. So:

- `"derp_map": ""` in the configuration: the library never reads the map. Where the rules need it (nothing kept, or the kept relay slow or not starting) the call returns no server and `"why": "map wanted"`.
- The app reads `region_map` as it always did (`URLSession`), and calls again with `"derp_map"` the JSON object, or `{}` if none came. A kept and quick relay costs no request, as in the Swift of before.
- Without `derp_map` everything is as it was: for a map whose server speaks 1.3.
- In Blood: `road.Options.reads_map`, then `map_wanted()` and `map_read(text)`; 8 s for it. The Blood app has it since `0e7f66da`.
- After a wanted map the kept relay is measured a second time: one connection more, in the slow case alone.

## The parts

| | |
|---|---|
| `blood/net/relaymap/choice.blood` | the rules alone, no clock, no network: says what to do next and is told what came of it; the regions as the app reads them |
| `blood/net/relaymap/fetch.blood` | the map over HTTPS: one GET, by length, in chunks or up to the end |
| `blood/net/libtailcat/nearest.blood` | measuring, all relays at once, a thread each, by the monotonic clock; the call |
| `blood/net/libtailcat/tailcat_nearest.h` | the header, ours; `tailcat.h` stays Go's. `build.sh` puts it with a module map into `OUT/CTailcatNearest` |
| `relay-choice/Tailcat.swift.patch` | the app's side |

The map and the relays are checked as every relay is: by the system's roots, or by the app's judge where one is set, so on iOS by Apple.

## The Swift's rules (READ, `apple/Shared/Core/Tailcat.swift`)

| | Rule | Lines |
|---|---|---|
| 1 | A kept region counts only if it was kept with the URL of the map now in use | 565 |
| 2 | It is measured. Up to and with 200 ms, or not measurable: a server starts on it, nobody else is asked | 51, 571-572 |
| 3 | Slower: the map is read and all in it measured. Left only if `near * 3 < kept * 2` and the number is another | 575-576 |
| 4 | If the nearer one does not start: the kept one after all | 578-583 |
| 5 | If the kept one does not start, or none was kept: map and measuring (again), the nearest | 585-591 |
| 6 | If none answered, or the nearest does not start: the library's own choice, and kept is what the address then says | 593, 634 |
| 7 | A time: `https://HOST/derp/probe`, HOST the first relay's name in the region that is not empty; one request not counted, then the better of two; status 200; a failure in the second leaves the first; whole milliseconds, cut off | 61-83 |
| 8 | Patience: 4 s without anything new for a relay, 5 s for the map | 66, 98 |
| 9 | All regions at once, but those with `Avoid`; the first to be done of two as quick | 102-106 |

**The Kotlin** (`android/vault/src/main/java/com/vulti/engine/Tailcat.kt`): there is **one** file, not two; the desktop app compiles Android's (`desktop/build.gradle.kts:79`). So two sets of rules, not three.

| | Swift | Kotlin |
|---|---|---|
| Kept from run to run | the region, with its map | nothing; the nearest at each start, and the same again for an hour in one process (86, 100) |
| Leaves a relay | slow and a third faster (rules 2, 3) | for any that is quicker, at the first start after the hour or in a new process. **So its address changes with a millisecond** |
| Nearest does not start | the library's own choice | no server until the next try (661) |
| First of the two counted requests fails | stops: not measured | the second still counts (126-128) |
| An answer whose body breaks off | none | counts (121) |
| The map with an error status | read all the same | none (105) |
| Patience with the map | 5 s | 4 s to connect, 4 s for each read |
| All together | no limit | 14 s for each relay |
| Clock for the time | the wall clock (`Date`): wrong if it is set meanwhile | monotonic; the hour by the wall clock |
| `Avoid: 1` | as true | as false |

## The copy built in

Decision 52: "a built-in copy of the relay list, used when no newer one can be read". `blood/net/relaymap/builtin.blood`.

- **Its date: 27 December 2026**, read once that day from `https://tailcat.dev/derpmap.json`: 1,383 bytes, four regions (New York, San Francisco, Frankfurt, Tokyo), SHA-256 `6930ba40b549a7f5f3533f105d7022cfc75dd48d98da8f4f818873920724fd9b`. **Not from tailcat v0.8.0, as the task said: Go's tailcat has no list in it** (READ, `tailcat.go` 104-137 at `b9491c13`: the address of the map, and what it read before, for an hour). Without a map it fails.
- It is used where a map is needed and none came that can be used: not read, not handed over (`"derp_map": {}`), not a map, or without regions. Only for tailcat's own map address. `"built_in": true` says so.
- A newer map wins whenever one comes. `"map wanted"` is as before, so an app that reads the map keeps doing so.
- **Nobody of it answers: no server**, as before, and the next start tries again. Else a first start without a network would take a relay by chance and keep it.
- What is kept looks as ever, and is measured against the map of the day at the next slow start. A relay that is gone from the net is left as any dead one.
- **It grows old with the library.** Before a release: `python3 checks/net/relaymap/list.py` says whether it is still the same (one request), `--write` renews it.
- For an agent on a server: one call, `tc_server_start_nearest` with its keys and nothing else, starts it, with no step before. The library tries tailcat.dev first and is turned away at once.

Seen: `live.sh ... builtin`, 15 of 15 on both back ends, two of them by the road, with a stand-in for all five names here, and Go's and Blood's clients through the relay chosen; 4 broken copies caught. No public relay was asked.

## A dead relay

Beyond the Swift, whose device stays for ever on a kept relay that is gone. An address names its relay, and the other devices learn a new one only when they meet this device, so a short dropout must not move it.

- A kept relay that does not answer at a start has the others asked. Nobody answers: there is no network, and nothing is counted.
- Others answer: the device starts on the kept one all the same, and the choice says since when it is silent (`"silent"`), which the app keeps beside the region and gives back. An answer at any later start, also a late one in the same call, wipes that.
- Silent at three starts, the first and the last at least an hour apart, no two of them more than a week: the nearest is taken, `"why": "switched"`.
- `road` keeps it by itself (`identity`). `Tailcat.swift.patch` does too now, in a `UserDefaults` entry of its own, so what released versions write and read of the identity is unchanged (not compiled). An app that keeps nothing of it behaves as before.
- **Its limits:** it is looked at when a server starts, so a program that runs for days stays on a dead relay until it starts again. And a start on a silent relay takes up to 4 s more, for the others.

Seen: `live.sh ... nearest`, 84 of 84 on both back ends (13 of them on this), with the road 2 more; the rules in `choice_tests.blood`; 7 broken copies caught. Without `Choice.doubts` the rules are still the Swift's, 22,800 of 22,800.

## Where the Blood is not the Swift

- Times by the monotonic clock, as asked.
- It connects to the addresses the map gives, IPv4 first, as the server then does; the app looks the name up. A map's own address (`tailcat.dev`) is looked up.
- A relay may take 12 s in all, the map 15 s, however it dribbles; 16 relays are asked at a time, 6 where the app judges certificates. The map in use has 4.
- The map's server may not send it elsewhere (a redirect is no map), and the map has to come by `https`. Today's comes straight (looked at once, by curl).
- TLS 1.3 alone. HTTP/1.1.
- Rule 6: Go measures by STUN and, if that gives nothing, takes any at random (READ, tailcat.go:1505-1525). Here it is any at random at once. This is only reached when no relay answers HTTPS, and then none can be used.
- Two as quick: the lower number; in the app whichever was done first.
- The two ports are opened by the app after the call. If that failed, the Swift of before would go on to the next relay; now the start fails and is tried again later.

## What ran

| Check | Result |
|---|---|
| `blood test blood/net/relaymap` | 16 of 16: the table of cases (199, 200, 201 ms; exactly two thirds and one less, at 201, 300, 301, 4000 ms), starts that fail in every order, regions, map answers |
| `checks/net/relaymap/swift.py`: **the Swift's own lines** beside the Blood, both back ends | 22,800 of 22,800 the same. How far that goes: there is no Swift here, so the 20 lines of `startTailcatServer` are taken out of the file and turned into Python line by line, by a table that stops at any line it does not know. Conditions, order and the 200 are the Swift's; what measuring and starting give is made up. Rules 1 to 6, not 7 to 9 |
| `live.sh ... nearest`, both back ends: relays of 1 to 260 ms and a map server on 127.0.0.x, and Tailscale's own relay | 74 of 74, with the map read by the app and by the road's caller: each `why`, who was asked how often (3 requests, 1 connection), relays and maps that say nothing, are gone, or have another's certificate; tokens; a Go and a Blood client through the relay chosen; no thread or descriptor left after 40, none after a cancel |
| the same built as for iOS, with a judge | 3 of 3 |
| Broken copies | `checks/net/relaymap/broken.py` 41 of 41 (`broken.txt`; one got through at first, a test was mended), `checks/net/libtailcat/broken.py` 19 of 19 (28 to 46), and the 28 older ones; an unbroken copy passes. At first a hang of the test itself counted as a finding for some; mended, all run again |

Rules 7 to 9 are compared by reading and by the live test, not with the app's code.

## For the Mac

1. `build.sh` as before; it says **26 functions** now. Copy the library as before, and the folder beside the header: `cp -R OUT/CTailcatNearest $H/Headers/` (H: the slice, `bindings/ios/CTailcat.xcframework/macos-arm64_x86_64`). The app's `SWIFT_INCLUDE_PATHS` names that folder; a module in a folder of its own name is found there (from memory of clang, not tried).
2. `git apply reports/net/relay-choice/Tailcat.swift.patch` in the experiment's worktree. It applies to 3f6bfc16 (RAN); it replaces the one of `vulti-wip/first-mac-build-15`, so take that one back first. Should it not after the experiment's own changes: only `Tailcat.swift` is touched, by four pieces.
3. Build twice: with the folder, and without it and with Go's library. **The second is the old code, line for line, but for two pieces moved into functions of their own (`listen`, `up`)**: when it builds, Go's library still works behind the same Swift. When Go's goes, everything under `#if !canImport(CTailcatNearest)` and its `#else` goes with it, some 110 lines.
4. Start the app twice with test keys: the log has `tailcat: relay chosen (kept: not measured, nearest: 41 ms)`, then `relay kept (kept: 41 ms, nearest: not measured)`, and the address is the same. The first line comes with the map the app read. That is 13 and 3 small requests to the public relays: once is enough.
5. To see it leave a relay: put another region of the map into the kept identity of a test device, far from there.
6. A probe build whose map is `http://` gets no map from this library: leave the folder out there, or give the map by `https`.

## For the owner

1. ~~A kept relay that is dead is never left~~ **decided 2026-12-27 (left to this work), and done**: see "A dead relay".
2. ~~Swift and Kotlin choose differently~~ **decided 2026-12-27: the Swift's rule.** This call has it. The Kotlin (Android and the desktop app) would have to keep the region and `silent` as the Swift does, and use this call; not written.
3. A region the library chose itself is kept with number 1, as an address does not carry the number (READ, RAN). Rule 3 then takes the same relay for another one. It costs a start on the same relay.
