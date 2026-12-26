# First Mac build, attempt 4: smaller tailcat fix in, timings and profiles redone, 54 more rows work

2026-12-26, Apple M5 Max, Xcode 27.2. App branch `vulti-wip/first-mac-build-a2` at `9f82f575` (local, not pushed). No Rust core, no Go tailcat, no iroh. The steps on iPhone and the network stack are in `first-build-attempt-4-stack-ios.md`.

- **No trap and no wrong result.**
- **It builds and runs** with the tailcat library from `ec530d78`. No Swift file had to change.
- **Size,** `strip -x`: app **29,126,853** bytes (attempt 3: 29,060,469; baseline: 57,768,072).
- **Speed:** unlock at 10,000 logins takes 2.5 s, Rust 5.3 s. First sync over tailcat: Blood and Go are the same.
- **The two slow rows are still slower, and drawing takes the time.** Neither is explained by time in the Blood core. See "Profiles".
- **The 1 MB answer buffer did not make core searches faster.**
- **Parity:** 122 of 221 rows work (68 in attempt 3), 39 in part, 2 open questions, 58 not tried.

Two agents worked on this. The first was lost before its report. "Recovered" marks its numbers, taken from complete result files; "second agent" marks what was measured afterwards.

## What was built from what

| Part | Identity |
|---|---|
| Blood core | `libvulti_blood.a`, sha256 `dfb1102ac31b13bb3dc09549c37bdbf51bc4917e52d22816b5711a220726bef8`, 8,971,008 bytes, from vulti-blood `eb3e875b`, fork `0.0.23 (#a6b7e1c4)`. Byte for byte attempt 3's. **Not** the current main: the owner put that build on hold, and no core was built from it |
| tailcat | sha256 `4f2d0dea1ca5e4ec…`, 3,515,576 bytes, 25 functions, from `ec530d78` (`blood/net` is unchanged up to `05918872`) |
| Tailcat for the local relay | the same source with the test-roots object, so that a relay on this Mac can be trusted |
| Walked app | a probe build: software keys in files, own bundle ids, test folders, sandbox. The signed app was not touched |

## Sizes

Bytes, arm64. Second agent.

| `strip -x` | Baseline | Attempt 3 | **Attempt 4** |
|---|---:|---:|---:|
| App, sum of files | 57,768,072 | 29,060,469 | **29,126,853** |
| Main executable | 44,261,656 | 17,162,616 | **17,229,000** |
| AutoFill executable | 9,229,520 | 7,621,152 | 7,621,152 |
| `vulti-mcp` / `vulti-native-host` / Safari | 96,040 / 76,400 / 78,792 | same | same |

| As built | Baseline | Attempt 3 | **Attempt 4** |
|---|---:|---:|---:|
| App | 77,776,280 | 44,385,557 | **44,460,373** |
| Main executable | 60,966,216 | 30,172,552 | **30,247,368** |

| Main executable, link map | Baseline | Attempt 3 | **Attempt 4** |
|---|---:|---:|---:|
| tailcat: Go, or Blood | 15,205,868 | 1,594,721 | **1,662,677** |
| Core: Rust, or Blood | 6,198,003 | 4,403,467 | 4,402,452 |
| App's Swift | 8,590,875 | 8,335,173 | 8,335,173 |
| `vulti_ffi.swift` | 659,869 | 1,663,948 | 1,666,464 |
| All file-backed sections | 38,176,798 | 16,254,736 | **16,324,981** |

The growth of about 66 KB is the newer tailcat (+67,956 in the link map).

## Timings

Medians in ms. The app here starts no tailcat, so its version does not matter to the first two tables.

**Screens, second agent,** 22:19 to 22:27, load 2.4 to 3.8, five rounds, the builds in turn, always in the order Blood, Rust, Blood with `VULTI_RUST` off. Six rounds were run. Round 1 was dropped before any result was read, because a script of mine was using the CPU.

| State drawn | Blood | Blood, `VULTI_RUST` off | Rust | Attempt 3, Blood | Baseline |
|---|---:|---:|---:|---:|---:|
| 1,000: launch to home | 197 | 198 | 197 | 181 | 179 |
| 1,000: name to code | 51 | 50 | 67 | 31 | 65 |
| 1,000: code answered to list | 395 | 394 | 681 | 398 | 680 |
| **1,000: unlock, both parts** | **446** | 431 | 746 | 433 | 745 |
| 1,000: open one letter | 71 | 70 | 60 | 66 | 91 |
| 1,000: open All | 2930 | 2838 | 3009 | 3076 | 2978 |
| 1,000: search "a" / "amber" / "mail" | 125 / 118 / 118 | 129 / 130 / 120 | 128 / 115 / 121 | 99 / 106 / 107 | 112 / 127 / 129 |
| **1,000: lock** | **901** (442 to 1114) | 580 (414 to 776) | 433 (207 to 484) | 405 | 190 |
| 10,000: launch to home | 199 | 194 | 195 | 183 | 177 |
| 10,000: name to code | 130 | 128 | 263 | 109 | 265 |
| 10,000: code answered to list | 2328 | 2342 | 5082 | 2374 | 5121 |
| **10,000: unlock, both parts** | **2461** | 2470 | 5339 | 2483 | 5378 |
| **10,000: open one letter** | **983** (906 to 1000) | 913 (593 to 927) | 709 (704 to 713) | 1039 | 695 |
| 10,000: search "a" / "amber" / "mail" | 148 / 125 / 123 | 163 / 137 / 145 | 154 / 151 / 130 | 101 / 110 / 110 | 129 / 147 / 154 |
| 10,000: lock | 91 | 88 | 89 | 62 | 96 |

`VULTI_RUST` on is how Vulti Blood ships and what attempt 3 used. "Off" is the same Swift as the Rust build.

**The same rows, recovered,** 21:04 to 21:15, load 3.0 to 4.0, one build after the other:

| | Blood | Blood, off | Rust |
|---|---:|---:|---:|
| 1,000: unlock / one letter / All | 496 / 60 / 3048 | 430 / 60 / 3274 | 740 / 71 / 3216 |
| 1,000: lock | 487 (435 to 579) | 382 (193 to 457) | 407 (194 to 553) |
| 10,000: unlock / lock | 2495 / 74 | 2568 / 65 | 5662 / 33 |
| 10,000: open one letter | 693 (638 to 1046) | 1052 (686 to 2445) | 716 (658 to 737) |

**Engines only, recovered,** 21:15 to 21:23, load 2.3 to 4.0:

| | Blood | Rust | Attempt 3, Blood |
|---|---:|---:|---:|
| 1,000: save all / unlock / read all | 542 / 449 / 8.6 | 1153 / 1047 / 40 | 530 / 443 / 4.6 |
| 10,000: save all / unlock / read all | 4556 / 4387 / 112 | 10,010 / 10,310 / 314 | 4569 / 4406 / 116 |
| **10,000: search "a" / "amber" / "mail"** | **0.49 / 0.08 / 0.72** | 0.35 / 0.14 / 0.34 | 0.48 / 0.08 / 0.74 |
| Bonjour, 1,000: linked / all across / one save | 1006 / 2957 / 158 | not run | 1007 / 1326 / 163 |
| Bonjour, 10,000: linked / all across / one save | 1018 / 8312 / 745 | not run | 999 / 8257 / 811 |

**Did the 1 MB answer buffer help?** No. Core searches at 10,000 are the same as in attempt 3.

### First sync over tailcat, through a relay on this Mac

Second agent, 21:53 to 22:07, load 1.9 to 3.9, Blood and Go in turn, same Blood core. Every run finished; in the ten rounds that logged their path, each went the way it was meant to.

| Medians in ms: linked / all across / one save | Blood | Go |
|---|---:|---:|
| 10,000, direct (5 runs) | 209 / 7269 / 741 | 214 / 7383 / 742 |
| 10,000, relay (5 runs) | 208 / 7336 / 746 | 214 / 7364 / 745 |
| 1,000, relay, the five asked for | 40 / 2063 / 165 | 43 / 376 / 164 |
| 1,000, direct, the same five | 45 / 2079 / 167 | 45 / 2079 / 163 |

**At 1,000 a median of five is chance.** A run takes either about 0.37 s or about 2.1 s (sometimes 3.1), with both libraries, and over Bonjour too. So I ran ten more of each with the link's log on:

| 1,000, all 15 runs | Under 1 s | Median of those |
|---|---:|---:|
| Blood, direct | 8 of 15 | 376 |
| Blood, relay | 9 of 15 | 373 |
| Go, direct | 5 of 15 | 380 |
| Go, relay | 10 of 15 | 379 |

**Where the 2 s comes from:** the app's sync, not the network. All 18 slow runs among the 40 logged ones have the line "fingerprints differ when quiet: a fresh sketch"; only 2 of the 22 quick ones do. The first exchange misses some logins, and `checkFingerprints` in `Link.swift` waits at least 1 s of quiet before it asks again. Attempt 3's "Blood is slower over the relay at 1,000" was most likely this.

A recovered series with the older tailcat (21:23 to 21:37) is in the raw files but not used here.

### Public relay

Not run again. `mac.sh`'s public part had run once, at 20:25, with the older tailcat (recovered): 494 of 494 calls the same as Go's, and all four pairings of Blood and Go connected in 2.1 to 3.1 s and closed cleanly. For Blood against Go on public relays, see `relay-blood-vs-go.md`.

## Profiles: where the time goes

Instruments' Time Profiler, attached with `xcrun xctrace record --attach` and exported to text. `sample` was not needed. Three traces each of Blood (as shipped) and Rust, 22:09 to 22:17. Load before each was 2.1 to 3.8, but the one-minute-earlier average was over 6 for the third Rust pair. Main thread, own time in ms, inside the measured window.

| Lock at 1,000 | Blood | Rust |
|---|---:|---:|
| The three locks | 428, 611, 214 | 422, 424, 445 |
| SwiftUI, AppKit, drawing | 293, 425, 136 | 280, 279, 290 |
| Swift runtime | 56, 88, 19 | 86, 81, 80 |
| App's Swift | 0, 1, 0 | 0, 1, 0 |
| **Core** | **0, 0, 0** | 3, 1, 0 |

| Open one letter at 10,000 | Blood | Rust |
|---|---:|---:|
| The three openings | 939, 618, 1015 | 716, 651, 718 |
| SwiftUI, AppKit, drawing | 347, 227, 349 | 282, 236, 279 |
| Swift runtime | 337, 207, 352 | 213, 229, 248 |
| App's Swift | 92, 41, 88 | 43, 44, 47 |
| Core, main thread | up to 35 | none seen in the top groups |

**"Lock is about 200 ms slower": still seen, but unsteady.** All ten untraced runs together: Blood 531, Blood with `VULTI_RUST` off 435, Rust 422. In my rounds alone the gap was larger (901 against 433). The profile rules out the core. The time is SwiftUI taking down the 800-row "All" list, which is still open when the lock is measured; a slow lock has more update and layout passes than a quick one. **Not explained:** why Blood gets more of them. The slowest locks (over 900 ms) were not caught in a trace; the slowest traced was 611.

**"One letter is slower at 10,000": still true, by about 200 to 270 ms.** The list is compared row by row twice after the tap. In two of three Blood traces the second pass came before the first drawing and was counted; in the third, and in all three Rust traces, it came after. The quick Blood run (618) beat Rust's three. So the difference is mostly when the second pass falls. What starts that pass was not traced.

**One real cost in the Blood core, in the background:** rebuilding the quick store after unlock takes 1,064 ms at 10,000 logins, Rust 843. The top frame is `Vec.insert`, called from `vulti_mac_quick.Store.insert` through `seal_slot`: 114 to 136 ms within the letter window alone. It runs beside the drawing, not in it. Keeping the activity log costs Blood about 500 ms, Rust about 1,035.

## Parity: the 221 rows of `baseline-features.md`

| Result | Attempt 3 | **Attempt 4** |
|---|---:|---:|
| Works | 68 | **122** |
| Part of it tried, and that part is right | 36 | 39 |
| Trap | 0 | 0 |
| Wrong | 0 | 0 |
| Open question, the same with Rust | 1 | 2 |
| Not tried | 116 | 58 |

**New under "works", 54 rows:**

| From | Rows |
|---|---|
| Recovered runs, 20:36 to 21:04, 40 rows | 2, 5, 6, 7, 9, 23, 27, 30, 33, 36, 39, 40, 43, 47, 48, 51, 66, 67, 79 to 84, 90, 92, 93, 98, 100, 102, 112, 124, 131, 143, 144, 154, 155, 167, 169, 220 |
| Second agent, 11 rows | 1, 52, 106, 108, 129, 130, 137, 142, 174, 178, 181 |
| The signed app (`first-build-signed.md`), 3 rows | 12, 125, 193 |

The recovered runs used the older tailcat. What the second agent saw:

| Row | Evidence |
|---|---|
| 1 | on an empty store the sheet shows once; after "Got it" and a restart it does not |
| 52 | a folded label group is still folded after lock and unlock |
| 106 | three photos: Previous, Next, Left, Right, "2 of 3", Esc closes |
| 108 | every button of the note's bar, Command-B and Command-K; the same text after lock and unlock |
| 129, 130 | a new picture key on A shows on B as "Made on Test Mac A", then "Checked on Test Mac A" |
| 137 | the decoy shows the same key pages |
| 142 | DELETE in the decoy: no vault left on this Mac. Files with random names stay in `slots`, with Rust too |
| 174 | no co-signer is offered on a Mac |
| 178, 181 | `ssh-keygen` through the test socket: "Sign once" and "Allow for 15 minutes" give signatures that verify, the next one needs no question, "Decline" fails, and the signature fails for another message |

**In part, 39 rows:** 15, 18, 19, 24, 25, 32, 35, 37, 38, 42, 49, 54, 71, 73, 85, 89, 101, 104, 111, 114, 122, 123, 132, 134, 136, 145, 147, 150, 152, 153, 164, 168, 175, 198, 208, 215, 217, 219, 221. Some of these:

- **18:** "Not a Vulti code" shows; the note for a passkey sign-in code does not. Same with Rust.
- **35:** card, ID and Wi-Fi are found; a secret key says "None found". Same with Rust.
- **42:** with a vault present the home offers no "Add vault", so a second one could not be made this way. That is in the app's Swift.
- **164:** what one locked device saves waits in the other's Inbox, but Get there does not find it. Same with Rust. **Worth a look:** the row says it should.
- **219:** the home screen shows in all eleven languages; only German and dark were seen further in.

**Open questions, both the same with Rust, so not Blood's:**

- **116:** a CSV opened while locked: nothing seen within 30 s. It may be the probe's way in.
- **209:** a login added 400 days back is not listed as "Not used". It may need recorded use, which my test login lacked.

Attempt 3's silent "Make key" (row 5) did not come up: in a true two-device vault the key is made.

**Compared with Rust:** the recovered scripts p1 to p7, px, it, rs2, lkA, lkB, and five of mine (health, decoy delete, note, photos, note menu) gave the same screens, but for the order of items made in the same second. The SSH and key-replacement pairs, 1, 52, 137 and 174 ran on Blood only. Some rows were set by calling the app's own function rather than by the screen, as in attempt 3.

Several scripts have `FAIL` lines from wrong button names or waits in the script. They were corrected and rerun, except for row 42 and the empty-store runs.

## What was not run, and why

- **58 rows:** most need a browser, AutoFill, an agent client, an iPhone or the internet. Rows 10, 109, 158, 160, 179 and 211 are among them; 10 cannot be reached, because an empty store has no Unlock button.
- **A core from the current main:** on hold.
- **Public relay in the app:** budget spent.
- **Two machines or two networks;** the camera; Touch ID in the probe.
- **A Rust Bonjour series** this time; attempt 3's stands.

## For the cloud session

| # | What | For |
|---|---|---|
| 1 | `Vec.insert` in `vulti_mac_quick.Store.insert`: the quick store's rebuild is 26% slower than Rust's at 10,000 | core |
| 2 | First sync at 1,000 loses 1 to 2 s in 28 of 60 runs because the first sketch misses logins, with either network library | app, sync |
| 3 | The list is compared twice after a letter opens at 10,000 | app |
| 4 | Lock with "All" open: SwiftUI's teardown, more passes on Blood, reason unknown | app |
| 5 | The 1 MB buffer changes nothing measurable in search; Blood's "mail" search is still twice Rust's (0.72 against 0.34 ms) | core |
| 6 | Row 164: Get does not find what the other locked device just saved | app |

## Raw files and state

`first-build-probe-4/`: scripts, the probe, result tables, sizes, `profiles/` as text. No vaults, keys or pictures. In `results/on1.tsv`, `off1.tsv` and `rust.tsv` the recovered lines come first (220, 560 and 330 lines); the rest are the second agent's six rounds. `results-new.tsv` and `results-v.tsv` are tailcat.

Nothing is committed or pushed. In the app worktree only the git-ignored tailcat library was replaced. My builds are unregistered from Launch Services, and no process of these runs is left.
