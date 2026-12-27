# The no-wait patch timed, the proxy, TLS 1.2, and the public relay again: entries 75(c, d, e, f), 76(c), 68's times

- **`Link-no-wait`: the median does not move, the slow first syncs go.** 1,000 made-up logins, all on the other device: median 1636 ms before, 1627 after (15 runs each); the slowest 3161 before, 1950 after. 4 of 15 took about 3.1 s before, none after.
- **`Tailcat.swift.patch` does NOT compile with the Blood library** (one name; one-word mend below). With Go's library it compiles. The other two patches apply and compile.
- **Proxy: yes.** With `HTTPS_PROXY` every connection to the relay went through it (23 of 23); with the relay in `NO_PROXY` none did (0 of 23).
- **TLS 1.2: the library names the cause, THE APP DOES NOT.** Neither device shows it on screen or writes it out.
- **Public relay, one run a side: 25 kB in the app Blood 679 ms, Go 608. 250 kB library to library Blood 3.88 s, Go 2.08 s.** This morning it was 3.07 against 3.53, so one run does not decide it.
- **18 public connections** (allowed 20).

2026-12-27, 18:12 to 19:14 +04, Apple M5 Max, macOS 26. vulti-blood main `9953eae2` (holds dc278344, e2e451b8, b4499293); network library, road and app rebuilt into fresh folders (`SCRATCH/mac3/e75`), fork compiler 0.0.23. Made-up vaults and software keys. Nothing committed or pushed.

## 1. The two Swift patches (75(e, f), 76(c))

Fresh `git archive` of 3f6bfc16, the built libraries copied in. Order: `harness-type.patch`, `Link-no-wait.swift.patch`, `Tailcat.swift.patch`. All three apply cleanly. `VultiHarness`, Release, arm64, own bundle id, ad hoc signature:

| Copy | Compiles |
|---|---|
| before: harness-type | yes |
| after: + Link-no-wait | yes |
| + Tailcat, Go's library | yes |
| + Tailcat, Blood's library and `CTailcatNearest` | **no**: `Tailcat.swift:586:37: error: cannot find 'relayMapURL' in scope` |
| the same, `relayMapURL` written `Tailcat.relayMapURL` (scratch only) | yes, and `tc_server_start_nearest` is linked |

The mend, for whoever keeps the patch: in `readMap()`, `URL(string: Tailcat.relayMapURL)` (`swift/Tailcat-with-the-Blood-library.diff`). The Blood branch was compiled only, never run.

**The `strings` check is blind in Release.** It says 0 for the patched harness, and also 0 for the same source WITHOUT the patch (compiled as a control, never run). So the code itself was searched for the constants that make up the text (`scripts/imm.py`): patched `_vulti._tcp` 0 and `_vbharness._tcp` 4; the control the other way round, 4 and 0. Release was run on that evidence, not on `strings`. In a trial run `dns-sd` saw instances of `_vbharness._tcp`, and none of the sampled sockets used port 47823.

### 15 first syncs of 1,000, before and after

Two devices in one process, both with the same build, over Bonjour; a new process and new vaults each run; the two builds took turns. The bench is `baseline-times.md`'s, plus one line: when both devices tell the same fingerprint. ms, from the host's start:

| | | Median | Least to most | Middle half |
|---|---|---:|---:|---:|
| Linked | before | 1033 | 990 to 1075 | 1007 to 1044 |
| | after | 1026 | 987 to 1160 | 1009 to 1050 |
| **All logins on the other device** | **before** | **1636** | **1559 to 3161** | 1595 to 3099 |
| | **after** | **1627** | **1572 to 1950** | 1599 to 1840 |
| **Both devices the same** | **before** | **1775** | **1694 to 3313** | 1732 to 3255 |
| | **after** | **1770** | **1710 to 2127** | 1736 to 2002 |
| One save, link open | before | 313 | 298 to 321 | 308 to 316 |
| | after | 303 | 294 to 320 | 297 to 311 |

- All logins over, sorted. Before: 1559 1577 1594 1595 1595 1613 1628 1636 1638 1649 1666 **3099 3137 3146 3161**. After: 1572 1575 1576 1599 1620 1620 1622 1627 1779 1829 1837 1840 1854 1856 1950.
- Both have a fast group near 1.6 s. The rest took about 1.5 s longer before (4 runs) and about 0.2 s longer after (7 runs). That fits a second sketch sent at once instead of after a quiet second; the log lines that would prove it were not taken.
- 30 of 30 ended well. Load 1.7 to 3.2. The owner had been idle for two minutes at the start but used the Mac at times during the series, which began at 19:01.

## 2. The proxy and TLS 1.2 (75(c, d))

The Blood app twice, by the relay alone (`VULTI_NET=tr`), under a sandbox that refuses every address but this Mac's. The relay is on this Mac, behind a TLS front with a throw-away certificate for `relay.example`; the proxy is a script that logs the request lines. Each run: `pair.sh` (add a device, unlock, changes both ways), then the automatic sync.

| | CONNECT lines | Connections at the relay | pair.sh | Automatic sync |
|---|---:|---:|---|---|
| no proxy | 0 | 23 | 184 / 1 | 28 / 0 |
| `HTTPS_PROXY` | **23** | 23 | 184 / 1 | 28 / 0 |
| and `NO_PROXY=relay.example` | **0** | 23 | 184 / 1 | 28 / 0 |
| and `NO_PROXY=elsewhere.example` | 23 | 23 | 184 / 1 | 28 / 0 |

- The one FAIL is the same in every run, with and without a proxy: `keepA.txt: expect Linked to Mac B`, asked in the same millisecond as the unlock. Not looked into.
- The app reads the environment. Started from the Finder it has none, so there is no proxy then (as with Go's).

**A relay held to TLS 1.2** (`proxy-tls/`):

- Library, `tc_info` and standard error: **"the relay, or a filter on the way to it, speaks no TLS 1.3, and nothing older is spoken here"**. The client's dial ends with "context deadline exceeded: " and the same words. Go's library comes through on 1.2.
- **The app says none of this.** The host stays at "Scan with the new device / Waiting to join" (60 s watched); the guest shows "Finding your device", then **"Connection lost"**. Its error field is empty and nothing is written out. By reading, `blood/net/road` calls the library's `info` (`road.blood` 852) but neither it nor `blood/ui_app` names `relay_error`.
- If the relay only hangs up, without TLS's alert, the library has no words either: `relay_error` is empty.
- It is not a storm: 17 or 18 tries in about 20 s for one device, the pauses growing to between 1.5 and 3 s.

## 3. Through the public relay (68)

New York, relay only, both ends on this Mac, on the same connection for both. As `relay-again-2.md`, one run a side; Go's library is the same file. Load 1.0 to 2.2.

| One way, ms | Blood | Go | Blood, this morning | Go, this morning |
|---|---:|---:|---:|---:|
| **25 kB, in the app** | **679** | **608** | 703 | 641 |
| 18 kB right after it, in the app | 1308 | 1403 | 1339 | 1247 |
| 25 kB, library to library | 674 | 613 | 691 | 617 |
| **250 kB, library to library** | **3879** | **2084** | 3065 | 3526 |
| 10 kB, first | 610 | 494 | 524 | 394 |
| five of 2 kB | 612 | 526 | 606 | 529 |

| In the app, ms | Blood | Go |
|---|---:|---:|
| Pairing: dial / connected / **both done** | 2645 / 3796 / **7954** | 2910 / 4031 / **8091** |
| Unlock: dial / connected / **open on B** | 2789 / 3952 / **4806** | 2880 / 3992 / **4963** |
| "fingerprints differ when quiet" | 1 | 0 |

- Blood is behind by 60 to 120 ms in every small library row, as this morning. Twice the same way, so probably not chance.
- 250 kB changed sides between two single runs. `parity-2.md` asks for five a side; that is 20 connections by itself.

| Public connections | Planned | Made |
|---|---:|---:|
| Library to library, Blood / Go | 2 / 2 | 2 / 2 |
| App, Blood / Go | 7 / 7 | 7 / 7 |
| **Total** | **18** | **18** |

All to one relay. Counted by `watch.py` from the system's list, ten times a second; a shorter one could be missed.

## Slips

- My first stand-in relay stalled on its own (two threads on one Python TLS socket): two runs, one with the proxy and one without, failed. Straight to the relay the app was fine, so I mended the stand-in and ran all four cases anew. The table has the new runs only.
- The first TLS 1.2 stand-in hung up without the alert; that is the "only hangs up" line above.
- A rehearsal of the app run was cut off after 1 s by a wrong limit of mine; I stopped its leftovers by pid.
- The queued script's own running total read 0 after the library runs (a shell pattern), so its extra stop at 12 would have been late by those 4. The stop for each run worked, and 20 could not have been passed.

## Needs the owner

- **Sleep and wake**: close the lid for 1, 5 and 30 minutes with two devices linked by the relay.
- **Change of network (75(b), 76(b))**: turn Wi-Fi off and on, or go to a phone's hotspot and back, while a sync is up.
- **Local network refused**: System Settings, Privacy, Local Network: switch the test app off, then try codes and sync.
- **A network with IPv6 alone**: join one (some phone hotspots) and open the test app.
- **Direct by IPv6 (76(a))**: a network that gives IPv6 addresses, with a second machine on it. This Mac has 0 global IPv6 addresses now.

## Not run

- The Blood branch of `Tailcat.swift.patch`; `Link-no-wait` over tailcat or at 10,000 logins.
- 250 kB in the app; a second run a side.
- Go's library in the app through the proxy (library to library only, where it asked the proxy too).

`relay-again-3/`: `sync/`, `swift/`, `proxy-tls/`, `relay/`, `scripts/`. The relay's address is replaced. The timing runs' vaults and pictures of codes are deleted; the vaults of the proxy runs stay in scratch.
