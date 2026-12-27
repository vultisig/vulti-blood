# Tailcat again, and the relay choice (entry 15)

2026-12-27, 01:18 to 01:55, Apple M5 Max. Test vaults and test keys only, probe builds, iroh never started. Both devices on one Mac, relay only, on a VPN.

## Outcome

- **25 kB one way is not level.** Through New York Blood took 1418 ms and Go 597. The mended library is no better here than before (1332 and 1280).
- **Pairing as a whole is level:** 7904 ms for Blood, 7998 for Go. The next message (18 kB) arrives as late with Go, so the slower 25 kB costs nothing in pairing.
- **The cause is found, and one changed condition removes it** on a relay on this Mac: `used` in `tcp6/input.blood`, line 233. Blood 941 to 966 ms, changed copy 316 and 320, Go 313 to 327.
- **`Tailcat.swift.patch` applies and compiles**, with the folder and without it against Go's library. No change was needed.
- **With the app's own map address, the patched app gets no relay and no tailcat address.** Both starts failed: the library cannot read `https://tailcat.dev/derpmap.json` from here. The app's own Swift read it 9 minutes earlier. Most likely that server does not offer TLS 1.3, the only version the library speaks.
- **With the same map served from this Mac, the choice works on the public relays:** New York (306 ms) was left for Tokyo (151 ms), and the next start kept Tokyo with the same address.
- **58 public connections; 65 were planned.** 30 of the 58 were a mistake of mine (see "Public connections"), so New York was run once a side, not twice.

## Timing in the app, public relays, ms

"This run" is main at `811afd74`. "Entry 4" is main at `ec530d78`.

| Run | Load | Pair: dial | connected | **both done** | Unlock: dial | connected | **open on B** |
|---|---:|---:|---:|---:|---:|---:|---:|
| **New York, Blood, this run** | 3.8 | 2608 | 3696 | **7904** | 2769 | 3817 | **4939** |
| New York, Go, this run | 3.3 | 2884 | 4065 | **7998** | 2812 | 3993 | **4959** |
| New York, Blood, entry 4 | 3.9 | 2886 / 2558 | 4151 / 3755 | **8516 / 7878** | 2803 / 2893 | 3811 / 3927 | **4995 / 5131** |
| New York, Go, entry 4 | 3.8 | 2576 / 3059 | 3504 / 4275 | **7490 / 8592** | 2655 / 2705 | 4487 / 3635 | **5638 / 4729** |
| Tokyo, Blood (unplanned) | 10.9 | 1414 | 2022 | **4302** | 1459 | 1982 | **2448** |
| Tokyo, Go (unplanned) | 6.1 | 1410 | 1868 | **3955** | 1557 | 2173 | **2837** |

| | Blood, this run | Go, this run | Blood, entry 4 | Go, entry 4 | Tokyo: Blood / Go |
|---|---:|---:|---:|---:|---:|
| Code read to `tc_client_new` | 0 / 0 | 0 / 0 | 0 | 0 | 0 / 0 |
| `tc_client_dial`, pair / unlock | 2608 / 2769 | 2884 / 2812 | 2886, 2558 / 2803, 2893 | 2576, 3059 / 2655, 2705 | 1414, 1459 / 1410, 1557 |
| First message there and back, pair / unlock | 1088 / 1049 | 1181 / 1180 | 1265, 1198 / 1007, 1034 | 927, 1213 / 1831, 930 | 609, 523 / 457, 615 |
| The app's own wait | 0 | 0 | 0 | 0 | 0 / 0 |
| **25 kB one way** | **1418** | **597** | **1332, 1280** | **617, 626** | **543 / 253** |
| 18 kB sent right after it | 1588 | 1390 | 1656, 1535 | 1435, 1427 | 746 / 722 |
| "fingerprints differ when quiet" | 0 | 0 | 0, 1 | 0, 0 | 0 / 0 |

- One run a side and place, so differences under about 1 s in the totals say nothing. The 25 kB row differs the same way in every pair.
- "Fingerprints differ" did not appear in public, but did on this Mac's relay: in 3 of 6 Blood runs and 1 of 4 Go runs.
- The Tokyo runs used the build for tests: the same sources, which also trust a test root.

## Why 25 kB is slower

The relay on this Mac, held back 153 ms each way, one way in ms:

| Library | Runs | 25 kB | 18 kB after it | Paired, median |
|---|---:|---:|---:|---:|
| Blood, main | 6 | 941–966 | 941–967 | 5955 |
| Go | 4 | 313–327 | 944–979 | 5982 |
| Blood, one condition changed | 2 | 316, 320 | 951, 964 | 5930 |

- **What is sent** (`results/flights.txt`, bytes with overhead): Blood needs two flights of 24.3 and 24.1 kB, Go sends 40.2 kB in one and 10.3 after it.
- **Why, read from the source:** in slow start the window grows only if at least half of it was in use, and Blood counts that in bytes. The app's second flight is 10.2 kB in five messages, just under half of a window of about 21.7 kB, so the window does not grow. gVisor counts segments, and small messages are segments too, so there it does. That about gVisor is from memory, not looked up.
- **The change** (`scratch-window.diff`): `c.flown * 2 >= c.cwnd` became `c.flown * 3 >= c.cwnd`. **It shows the cause and is not a proposed mend.** Counting segments, as gVisor does, would be one. The `blood/net` tests were not run on it.

## The relay choice

### Building

| | Result |
|---|---|
| `git apply` on `vulti-wip/first-mac-build-13` | applies |
| With `CTailcatNearest` and Blood's library | compiles; the app has `tc_server_start_nearest` |
| Without the folder, with Go's library | compiles; the app does not have it |
| Module in a folder beside the header | found through the existing `SWIFT_INCLUDE_PATHS`, as the text expected |

Compiled as probe builds. The branch's own project, the signed app and iPhone were not built.

### Public relays

| Start | Map | Log | Address | Connections |
|---|---|---|---|---:|
| 1. Nothing kept | `tailcat.dev` | `server did not start (tailcat status 5: no relay region was given, and there is no relay map to choose from)` | none | 2 |
| 2. Again | `tailcat.dev` | the same | none | 2 |
| 3. New York kept | same content, https from this Mac | `relay switched (kept: 306 ms, nearest: 151 ms)` | `a463d48d` | 6 |
| 4. Again | as 3 | `relay kept (kept: 151 ms, nearest: not measured)` | `a463d48d`, the same | 2 |

- Addresses are shown as the start of a hash. Starts 3 and 4 use the build for tests, which has to trust this Mac's map server.
- **Starts 1 and 2 are the finding.** I launched them together, so the second went out before I had seen the first fail.
- **About the map's server:**
  - A handshake with TLS 1.2 alone succeeded, certificate verified. One with TLS 1.3 alone, limited to 15 s, printed nothing; I did not record how it ended.
  - A map server on this Mac limited to TLS 1.2 gives the same error text, and no certificate complaint either.
  - So TLS 1.3 is the likely cause, not a proven one. `relay-choice.md` looked at that server with curl, which also speaks 1.2.
- **A way out to weigh:** let the app fetch the map and hand it over, or have the library speak TLS 1.2 for the map alone.

### Relay on this Mac, no public connection

Nothing answers at port 443 here, so no relay can be measured in these.

| Case | Blood, new Swift | Go, old Swift |
|---|---|---|
| Nothing kept | `chosen`; region kept | nearest; region kept |
| Again | `kept`, same address | same address |
| Kept with another map's address | `chosen` | not run |
| Kept region that cannot start (number 0) | `fell back`; the new region kept | "kept region failed; choosing again" |
| **Kept relay is dead** | `kept`: starts on it and stays | starts on it and stays |
| **Kept region without a relay in it** | `kept`: starts, and nobody can reach it | not run |

The dead relay is point 1 of "For the owner" in `relay-choice.md`, now seen on the Mac with both libraries.

### Against the rules table

| Rule | Shown |
|---|---|
| 1 kept only with its own map | this Mac |
| 2 up to 200 ms, or not measurable: stays | public (151 ms), this Mac |
| 3 slow and another a third faster: leaves | public |
| 4 the nearer one does not start | **not shown** |
| 5 the kept one does not start | this Mac, without measured times |
| 6 none answers: any of the map | this Mac |
| A slow kept relay with none much nearer | **not shown** |

## Public connections

| | Planned | Made |
|---|---:|---:|
| Timing, New York, Blood / Go | 14 / 30 | 7 / 7 |
| Timing, by mistake, Blood / Go | 0 | 15 / 15 |
| Relay choice, 4 starts | 21 | 12 |
| Two handshakes with the map's server | 0 | 2 |
| **Total** | **65** | **58** |

- **The mistake:** two runs meant for the relay on this Mac went public. A wrong file name left the map address empty, and an empty address means the app's own public map. I counted them as the first of the two runs a side and made only one more each. The scripts now refuse an empty map.
- 56 were counted from the system's connection list (`scripts/watch.py`); the two handshakes were counted by hand. `plan.txt` has the plan and each change with its time.
- Go's library opened no measuring connections of its own this time, unlike in entry 4's C runs.

## Not run

- A second New York run a side.
- A successful start with nothing kept on the public relays.
- Go's library behind the new Swift on a public relay.
- Any run on the changed copy through a public relay, or the `blood/net` tests.
- `Link.swift.patch`: not applied, as ordered.

## Files and state

- `relay-again/`: `plan.txt`, `scratch-window.diff`, `results/`, `scripts/`. Real paths and local addresses are replaced.
- **Library:** entry 13's build from `811afd74`, which is still main; `blood/net` is identical. Fork compiler `0.0.23 (#a6b7e1c4)`, 26 functions, 3,668,280 bytes, sha256 `ee9fa5190075565e...`. Go's is the archive of entry 4.
- **Timing app:** entry 4's sources with the library replaced.
- **App branch** `vulti-wip/first-mac-build-15` at `848ffe78`: the patch as it is, one local commit, not pushed.
- Removed: the probes' settings files, caches, saved window states, test stores and Launch Services entries. No process of mine runs.
- **`defaults domains`**, which I ran to list settings files, hung for two minutes and I ended it. It may have raised a macOS question on screen; I did not look.
