# The setup fault, and the "silent guest" limit

2026-12-25, Linux x86-64 cloud container, 4 cores, at `align-core` `3f6bfc1`. Files: `setup-fault/`. The fix is the branch `harden-setup-roster`, kept as patches in `setup-fault/branch/` and **not pushed**.

## 1. A vault setup that fails at once: a race in the app

**Cause.** App code, not the test rig. The host sends `roster` to one guest and then to the other, with relaying already on. The guest with the lower id opens the peer link as soon as it has its roster (`peer_offer`, APP-PROTOCOL.md setup step 5). If that offer is back before the host has sent the second roster, the host relays it first, and the other guest refuses it: `ProtocolException: relay before roster` (`Engine.kt:1376`, `SetupState.handle`). It sends an error and closes; the whole run fails.

The two symptoms are one fault seen at two moments: `RemoteError` when the host reads the guest's error, `SocketException` ("Broken pipe") when it writes to the closed connection first. No port reuse, no listener race, and no connection refused.

| Host | Where | Race |
|---|---|---|
| Windows, Linux: Add vault, three devices | `SetupHost.kt:130` | yes |
| Android: Add vault, three devices | `Engine.kt`, `hostSetup` | yes |
| Android, Windows, Linux: Add device | `Engine.kt`, `hostAddDevice` | yes, when the device that still has the vault has a lower id than the new one |
| Mac, iPhone: both | `Setup.swift`, `AddDevice.swift` | **no, by reading**: relaying starts after both rosters are sent, and `Mailbox` keeps what comes early |
| Two-device setup; Add device with the emergency key | | no: there is no peer link |

- A Kotlin guest refuses the early message. A Swift guest would keep it (by reading).
- **The code is the same on `origin/main`**, so released apps have it, on this branch or not.
- **There is no Rust path.** Setup is not in the core; the same Kotlin runs with `vulti.rust` on and off. Swift needs no change.

**What a user would see.** Setup or Add device fails with a line such as "relay before roster" or "network: Broken pipe", and has to be begun again. In the forced runs it fails before anything is saved. Between real devices the first guest's answer has to cross the network, so the host must be held up for some milliseconds between two sends: rarer than here, not impossible. **How often it happens in the field is not known.**

**Reproduced.**

| Run | Setups | Failed |
|---|---|---|
| one at a time, other suites beside it (base and `6505d9a`; four runs) | 493 | 2 |
| six at a time, base, with full stacks | 195 | 1: the stack above |
| forced: the host stands still 500 ms after the first roster (`1-failing-test.patch`) | 3 hosts | **3 of 3, "relay before roster"** |
| forced, with the fix, switch on and off | 3 hosts | 0 |
| six at a time, with the fix | 554 | 0 |
| six or eight at a time, load 14 to 28, base | 2,032 | 6 |
| eight at a time, load 25, with the fix | 2,000 | 0 |

The forced test is the proof. The long loops agree: at the base's rate, no failure in 2,000 would come by luck about once in 370 times.

**Proposed fix** (`2-fix.patch`, 3 places). The roster goes first to the guest that waits, the one with the higher id. No message, format or key step changes, and old and new devices still work together. A fixed host is enough; guests need nothing. An old host with a new guest keeps the fault: that could be closed as well by a guest that holds a relay until its roster, not proposed here.

**Checked with the fix** (switch on): engine test `add` 129, `setupfail` 98, `root` 106, all passed. Desktop `RosterOrderTest`, `DesktopLoopbackTest`, `OneDeviceTest`, `SigningRootTest`: 36 passed, 1 failed, see "Another lead". The full Linux suites: below. **Not run with the fix**: anything on a Mac or a real network. Both patches apply to `3f6bfc1` and `6505d9a`.

```
git apply 1-failing-test.patch     # fails, 3 of 3
git apply 2-fix.patch              # passes
cd desktop && xvfb-run -a ./gradlew test --tests '*RosterOrderTest' --rerun -Pvulti.rust=on   # and off
```

`instrument.patch` prints the stacks and `SetupProbe.kt` is the loop (`PROBE_THREADS`, `PROBE_SECONDS`); neither is for the repository.

## 2. The "silent guest" limit: a test's number, not the product's

**What it protects.** After an emergency key is exported, a guest whose connection is open but silent must not hold the host for ever. The product waits **15 s** for the guests' `saved` (`EngineConfig.savedTimeoutMs`, Apple `KeyChangeWait.saved`). The test sets that to 2 s, and allows 1.5 s for all the work around it: 3,500 ms. No user meets the 3,500 ms.

**Where the time goes**, from the second scan to the outcome, machine idle:

| Step | Debug core, base (3 runs) | Release core, `6505d9a` (2 runs) |
|---|---|---|
| Guest connects; dealings | 59 to 76 ms | 39 to 42 ms |
| Guests' new shares | 186 to 188 | 31 to 36 |
| Host's new share and the emergency key's | 366 to 368 | 63 to 65 |
| **Seal the key: PBKDF2, 2^20 rounds** | **656 to 657** | **664 to 666** |
| Host saves | 123 to 136 | 8 to 13 |
| *The wait itself* | *2,000* | *2,000* |
| `done`, with a fixed 200 ms sleep | 217 to 218 | 203 to 204 |
| Host opens the vault | 177 to 186 | 73 |
| **Total** | **3,784 to 3,821: fails** | **3,086 to 3,096: passes** |

- **The debug library** costs about 700 ms of it. Users have release builds.
- **PBKDF2** is the largest piece, and the same in both. `sha2` uses the CPU's SHA instructions where there are any; this Xeon has none (`sha_ni` is not in `/proc/cpuinfo`). A user with such a PC waits about 0.7 s once, when an emergency key is made or read under a passphrase. The rounds are the key's protection: **not a thing to lower**.
- **The Mac's total is not known.** That check passes there, so it is under 3,500 ms. Its PBKDF2 is reported as 56 to 66 ms with SHA instructions (`hardening/hashes.md`, `crypto/keys.md`), against 660 here.
- Other cloud sessions met the same: 3,781 ms (`agent-delete.md`); 3,700 and 4,005 ms under load, and a pass when quiet (`rules.md`).

**Verdict: a test constant, not slowness in the product.**

**Done in the branch's second commit** (test only). The check already asks that the host names the silent device as unconfirmed, which it could not if it had waited for that device's save. The time only has to show that the wait ended. So give the work 4 s in place of 1.5, and keep the silent guest silent for longer than that: `Thread.sleep(savedMs + 6_000)`, `poll(savedMs + 5_000)`, `took < savedMs + 4_000` (`PrevShareTests.kt:394`, `400`, `406`). It makes the test about 3.5 s longer. Leave `savedTimeoutMs` as it is.

## The Swift hosts, line by line (read, not run)

Safe, for two reasons, each enough by itself. Lines at `3f6bfc1`, in `apple/Shared/Core/`.

1. **Relaying starts only after both rosters are sent.**
   - Setup: `Setup.swift:165` sends the roster to every guest; the two relay tasks are made at `Setup.swift:168-170`, after that loop.
   - Add device: `AddDevice.swift:137-138` send the two rosters; the relay tasks are made at `AddDevice.swift:141`.
   - The channel sends in the order of the calls (`Connection.swift:273-289`). Only priority messages go ahead (`Wire.priority`), and neither `roster` nor `relay` is one. So a relayed message is behind that guest's roster.
   - An offer that comes before the relay task exists is not lost: `Mailbox.push` keeps it (`Async.swift:75-89`), and the task takes it with `src.next("relay")` (`Setup.swift:286`).
2. **A Swift guest does not refuse an early message.** It waits for `roster` by type (`Setup.swift:403`, `AddDevice.swift:273` and `412`), and `nextRelay` picks the offer up afterwards (`Setup.swift:550-555`). So a Swift guest is safe with an unfixed Kotlin host too.

Add device with the emergency key (`EmergencyKey.swift:1041`) has one guest and no peer link.

## The branch `harden-setup-roster`

Two commits on `3f6bfc1`, as `vulti-admin`. **Not pushed**: the brief for this work says to push nothing to the public repository, and the owner has not said otherwise here. It is in `setup-fault/branch/`; `git am` of the two on `3f6bfc1` gives the same tree (checked).

<!--suites-->
Every Linux suite at the tip `e395b7c`:

| Suite | On | Off |
|---|---|---|
| fmt, clippy `-D warnings` | clean | |
| Rust, debug | 743 passed, **2 failed**, 15 ignored | |
| Rust, release | 752 passed, 0 failed, 8 ignored | |
| Long convergence test | passed | |
| Desktop | 426 passed, **1 failed** of 427 | 426 passed, **1 failed** of 427 |
| Android unit (ONNX stand-in, no `checkNativeLibs`) | 39 passed | 39 passed |
| Engine all / retireddecoy / item | 1494 / 107 / 112 passed | 1494 / 107 / 112 passed |

Desktop has 427 tests, 424 of `align-core` and the 3 new ones. The branch changes no Rust.

Each failure also happens at `align-core`, by my own rerun there:

- **Rust, debug**: the two known tests of `protocol_wipes.rs`, the same two at `3f6bfc1`.
- **Desktop, on**: `OneDeviceTest.setUpOpenWithTheKeyMakeNewKeysAndRestoreOnANewDevice`. **Desktop, off**: `TwoDeviceTest.aPictureMadeHereIsCheckedOnThePhone`. Both say "timed out on ChoosePicture": the debug core did not make a key picture within the test's 20 s, with three suites side by side on 4 cores. No roster is involved.
  - At the tip with only the engine test beside them, both pass, on and off.
  - At `3f6bfc1`: held to one CPU core, both fail with the same words, in two runs of two. With ordinary load beside them they passed there, two of two. So it is shown for a machine short of time, not for the very load of the full run.
<!--/suites-->

## Another lead: settled as far as it can be

`browserFillsTheCodeOnlyWhileUnlocked` ("locked: only this device's piece"): see `locked-code.md`. No whole code in 4,026 tries under load; a way for the code to go missing was found and forced.

## Needs a Mac

`W` is a worktree of the branch, made with `git am` as above; the core's debug library must be built in it.

```
cd vulti-blood/harness-agent-tools/suites
bash real.sh  $W /tmp/real-on  on       # the unmodified harness; Mac unlocked; then again with off
bash apple.sh $W /tmp/ap on             # typechecks, and the harness on a copy; then off
# Forced order: the Swift hosts stand still 500 ms after the first roster. In a scratch worktree S, never the branch.
git -C $S apply .../setup-fault/swift-forced-order.patch      # NOT compiled here
NOTYPE=1 RUN="--two-device --add-device" bash apple.sh $S /tmp/forced on    # --two-device runs SetupTest first, three devices
```

- Expected of the forced run: everything passes, as the Swift hosts have no race. A failure would mean the reading above is wrong.
- The total of the "silent guest" check on a Mac: `sh android/engine-test/run.sh prev` prints it.

## Summary

1. The setup fault is a real race in the app, not the test rig: a guest's message can overtake the other guest's `roster`.
2. Affected: Add vault with three devices, hosted by Windows, Linux or Android; and Add device from those, for some ids. Not Apple, by reading.
3. It is on `origin/main`, so in released apps. How often users meet it is not known; it needs a delay of milliseconds at the wrong moment.
4. The run fails and has to be begun again; in the forced runs nothing had been saved.
5. A test forces it on all three hosts, 3 of 3. With the fix it passes, switch on and off.
6. The fix is three lines of order, in the local branch `harden-setup-roster`, given here as patches. No protocol or cryptography change; no Rust or Swift part.
7. The Linux suites ran at the branch's tip; what failed also fails at `align-core`. Not run: a Mac, a real network. The branch is not pushed.
8. The 3,500 ms is a test's budget. The product waits 15 s.
9. The time goes to the debug library (about 700 ms) and PBKDF2 on a CPU without SHA instructions (660 ms). On the release core the check passes here. Recommended: a wider budget in the test.
10. The 2FA test that failed once: `locked-code.md`. No whole code in 4,026 tries.
