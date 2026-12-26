# iroh back in Vulti Blood, on a Mac

2026-12-26, Apple M5 Max, Xcode 27.2, cargo 1.100.0. App branch `vulti-wip/first-mac-build-iroh` at `ae85e951` (local, not pushed), which is `9f82f575` plus the link settings of `mac/iroh-shim/link.patch`. Blood core and tailcat, Rust iroh. An experiment: test keys and test vaults only.

- **It works.** Two copies of the app paired and synced over iroh alone, direct and relay only, and a Rust-core copy with a Blood-core one. 0 failed steps, 0 traps.
- **No name is defined twice** in the core, tailcat and iroh: 334, 65 and 37,241 names, none shared. No Rust runtime or allocator clash: only iroh has any Rust in it.
- **Size:** iroh adds **11,849,952** bytes to the app with `strip -x`, and **8,885,392** with full `strip`, which is what the project's archive setting does. The "about 7 MB" estimate was the link map's share; Rust's symbol names and tables come on top.
- **Relay only, through iroh's public relay, pairing took 3.9 s,** code read to both done. Blood's tailcat took 10.9 s through its public relay earlier today. One run each, different relays and loads, so this shows a difference and not its cause.
- **Two of the shim's scripts do not work on a Mac as written** (below). A small fix is tested and attached.
- **It was a probe build that was walked:** software keys in files, a sandbox, a bundle id of its own. The branch's own app was built and not launched.

## The shim's instructions, as they went on this Mac

| Step | Result |
|---|---|
| `build.sh` | builds, then **stops with exit 1**: it finds 0 of the 20 functions. The library is there and right |
| `link.patch` | applies |
| `same-names.sh` | says "none in more than one", but **read only 1,454 of 37,241 names**, and none of the `vn_` ones |
| `check/size.sh` with the guessed `LDLIBS` | works: adds 8,815,232 bytes to a stripped program, 3,571,264 compressed |
| `VultiHarness --iroh`, once | all 28 checks passed |
| 20 functions | right; the task's 21 was a miscount |

- **Cause of both faults:** Xcode's `nm` is LLVM 21. Rust's objects also carry LLVM 23 bitcode, and `nm` gives up on them.
- **Fix:** `nm --no-llvm-bc`, on macOS only. With it `build.sh` ends with "20 functions, 121891600 bytes" and `same-names.sh` reads all 37,241 names, still none shared. Diff: `iroh-back/shim-nm.diff`. My own reader of the Mach-O tables, `syms.py`, gives the same counts.

## The link settings, and what was measured with which

- I first restored the settings myself (`faaef51f`), before the shim landed. For macOS they are **the same** as `link.patch`. Mine also restored the iPhone's 36 lines in the project files. `ae85e951` takes those out, so the worktree now matches the patch exactly.
- **All results count for both.** The app's main executable is the same byte for byte with either. The library is the same file too, from the repo's own script, from `build.sh` and in the baseline.
- The app runs, the harness and the timings were made with `faaef51f`. The final build, the sizes again and the name checks were made with the patch.
- **`drop-in.sh --keep-iroh`:** `iroh-back/drop-in-keep-iroh.diff`. It leaves both project files exactly as `drop-in.sh` plus `link.patch` do. Only its settings part was run, not the whole script.

## Build and names

- **vulti-net:** `scripts/build-vulti-net.sh apple`, offline and `--locked`, 221 s for four targets. The crate and its lock are unchanged.
- **App:** Release, arm64, `VULTI_RUST=YES`, no error and no linker warning.
- **Core:** attempt 3's archive (`dfb1102ac31b13bb...`), not rebuilt. It has all 329 functions of the header. The 1 MB answer buffer is in the Swift file alone.
- **Better than the baseline here:** the Rust core and iroh there both define 2,486 of the same names, allocator included. The linker took one of each.

## Sizes

Bytes, arm64, unsigned, same method as before. "Without iroh" is attempt 4's build of `9f82f575`, with the same core and tailcat.

| | Baseline | Without iroh | **With iroh** | iroh adds |
|---|---:|---:|---:|---:|
| App, `strip -x` | 57,768,072 | 29,060,677 | **40,910,629** | 11,849,952 |
| Main executable, `strip -x` | 44,261,656 | 17,162,824 | **29,012,776** | 11,849,952 |
| App, `strip` | 53,681,512 | 28,498,213 | **37,383,605** | 8,885,392 |
| Main executable, `strip` | 40,780,504 | 16,902,584 | **25,787,976** | 8,885,392 |
| App, as built | 77,776,280 | 44,386,117 | **57,749,349** | 13,363,232 |

The AutoFill, Safari and helper executables are the same size with and without iroh, `strip -x`.

| Main executable, link map | Baseline | Without iroh | **With iroh** |
|---|---:|---:|---:|
| App's Swift | 8,590,875 | 8,335,173 | 8,377,220 |
| Core: Rust, or Blood | 6,198,003 | 4,403,464 | 4,403,419 |
| `vulti_ffi.swift` | 659,869 | 1,666,464 | 1,666,272 |
| tailcat: Go, or Blood | 15,205,868 | 1,599,452 | 1,599,452 |
| **iroh, without Rust std** | in the next row | 0 | **6,597,496** |
| **Rust std** | 6,994,527 with iroh | 0 | **371,715** |
| All file-backed sections | 38,176,798 | 16,261,680 | **23,469,107** |

- **Rust std** is the objects of `std`, `core`, `alloc`, `compiler_builtins`, `panic_unwind` and what they bring for backtraces. Generic std code built inside iroh's crates counts as iroh.
- **Where the `strip -x` bytes go:** 7,207,427 in sections, about 4.6 million in symbol and link tables. `strip -x` keeps global names, and Rust's are long.

## What ran over iroh

Tailcat off, a different Bonjour type on each copy, no Tailscale address. So only iroh could join them. Each run: pair, lock both, unlock together, a login added on each, a password changed on B, lock. Every login was compared with what was typed.

| Run | Way | Steps | Result |
|---|---|---:|---|
| Blood and Blood | direct | 113 | all right |
| Blood and Blood, iroh kept to its relay | relay throughout | 113 | all right |
| **Rust core shows the code, Blood core reads it** | direct | 113 | all right |
| Both transports on, tailcat by the relay on this Mac | tailcat won every race | 113 | all right |
| `VultiHarness --iroh`, Blood core | both | 28 checks | all passed; iroh gets through with tailcat down |

| Step, one run each | iroh direct | iroh relay | Rust with Blood | tailcat, public relay (earlier) |
|---|---:|---:|---:|---:|
| Pairing: code read to connected | 1.9 s | 1.6 s | 1.7 s | 6.4 s |
| Pairing: code read to both done | 2.1 s | **3.9 s** | 2.0 s | **10.9 s** |
| Unlock: code read to vault open on B | 1.2 s | 2.0 s | 1.2 s | 7.3 s |
| Login saved on A is on B | 0.14 s | 0.40 s | 0.22 s | 0.57 s |
| Login saved on B is on A | 0.14 s | 0.31 s | 0.14 s | 0.54 s |
| Password changed on B is on A | 0.42 s | 0.31 s | 0.40 s | 0.60 s |

- **The load was high:** 16.8, 11.1 and 10.2 at the start of the three iroh runs. Tailcat's was 7.5. About 1 s of each connection is the app's own wait.
- "Fingerprints differ when quiet: a fresh sketch" came 3 times by relay and once with the Rust core on one side. It put itself right. Attempt 3 saw it over tailcat too, so it does not belong to one transport.
- Relay only is the library's own option, set by the probe. The app always allows direct.

**Public contact:** 15 device starts and 19 dials to iroh's public relays, all with new test keys. No loop. That is over about 20 if starts and dials are added together. Two launches for the switch had the network blocked, and the timings below used no relay.

## Timings: iroh with either core

The engines without screens, medians in ms, both devices on this Mac, runs taken in turn. The baseline had no iroh numbers, so I made them with the same harness.

**No relay here.** I used a scratch copy of vulti-net with four small edits that lets two devices meet on 127.0.0.1 (`iroh-back/bench/vulti-net-no-relay.diff`). All completed runs went direct. "Linked" therefore leaves out finding a peer through a relay.

| Linked / all logins across / one save | Rust core | **Blood core** | Blood tailcat, attempt 3 |
|---|---:|---:|---:|
| 1,000 | 71 / 1429 / 329 (1) | **44 / 397 / 144** | 43 / 387 / 139 |
| 10,000 | 481 / 12469 / 1700 | **219 / 7680 / 738** | 251 / 7655 / 792 |

(1) Four runs: in the first, the two did not link within 60 s. Blood linked in 10 of 10. Attempt 3 saw the same once with Go's tailcat. I did not look for the cause.

- **At 1,000, "all across" is unsteady.** Blood: 372, 396, 397, 2074, 3059. Rust: 738, 756, 2102, 2150. The slow runs are about 2 s longer, on both cores, as Go's were in attempt 3.
- **Load:** 3.0 to 4.0, but 6.8 in Blood's first run at 1,000.
- With the same core, iroh and tailcat take about the same time. The core decides the rest.

## Parity

| Row | Result |
|---|---|
| **214**, the "On trial" section | **works.** Shown, on by default; off is kept over a relaunch and iroh is then not started; on again. Counts after two races: tailcat first 2, iroh also connected 2 |
| 213, Settings | its missing section is back; the rest of the page was not walked again |
| 13, 14, 166 | work over iroh alone. The code was handed over as a picture, not by camera |
| 57 | shows "direct" and "relay" rightly over iroh |
| 135, 156 | in part: a new device was added and holds the vault |
| 164, 165 | in part: a locked device reached an unlocked one over iroh, with nothing new to bring; a device with only an iroh address was reached. Not two networks |

The other **28 of the 38 rows** that name iroh were not tried over it: 5, 6, 8, 19, 21, 80, 81, 82, 102, 130, 136, 140, 145, 146, 147, 148, 151, 152, 155, 157, 158, 159, 167, 168, 169, 181, 189, 206.

## Not done

- Two machines or two networks; sleep and wake; a relay lost midway.
- Blood showing the code to a Rust-core device: left out to keep to the connection limit.
- The branch's own signed app with iroh, and so its new keychain item `tailcat.identity.iroh`.
- iPhone: its libraries were built, and nothing was linked.
- `check/check.py`: Linux only.

## State left behind

- **Worktree `first-mac-build-iroh`:** two commits, `faaef51f` and `ae85e951`, clean, not pushed. Ignored by git: the iroh library for macOS, and the iPhone slices from the repo's script.
- **vulti-blood, uncommitted:** this file and `iroh-back/`. `drop-in.sh` and `mac/iroh-shim/` are not changed.
- No process of mine is running. The probe's two settings files are removed.
