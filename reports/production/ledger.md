# Towards production: the bar, platform by item

Built by `checks/ledger/production.py` from main cff098ac (2026-12-31T20:28:09+00:00); do not edit. The bar is point 4 of `BRIEF.md`, plus the release-build (E) and 0.0.27 (V) columns. Nothing here says ready, secure, verified or equivalent.

🟢 a report shows the whole item ran there, with counts. 🔴 a report shows it failing or missing. **run**: a check exists and has not been run or reported there. **device**: needs a device (which and what: below). **nobody**: no check or no owner of one (who should: below). 

**22 green, 28 red, 45 run, 30 device, 57 nobody.**

## Where we stand on the six steps (decision 77)

| Step | Cells | 🟢 | 🔴 | open |
|---|---|--:|--:|--:|
| 1. Main green | gate | met at `658cd59e`; 1103 commits outside reports and checks since | | |
| 2. Pins to Blood 0.0.27 (compiler suite, core re-proof) | C, V | 10 | 1 | 13 |
| 3. Upgrade and mixed-fleet runs committed | U, I | 0 | 4 | 20 |
| 4. Release check green per platform | E, T | 12 | 4 | 8 |
| 5. Separate apps first | F, U, S, T, C, P, L, M, H, R, D, E, V | 22 | 24 | 110 |
| 6. Upgrade in place | I, H | 0 | 4 | 20 |

**Current step: 2. Pins to Blood 0.0.27 (compiler suite, core re-proof)** (the first whose cells are not all green).

**The three largest blockers of step 2 (pins to 0.0.27):**

1. Android, the Apple builds and wasm have no reported re-proof on the pin (cells C and V read "run").
2. Wear's 32-bit library is not on the pinned compiler.
3. The core report on main still says 23 of 45 harnesses (the session reports 42).

| Platform | F | U | I | S | T | C | P | L | M | H | R | D | E | V | Rows built / fully evidenced |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| Mac | run | run | run | 🔴 heap | run | run | 🔴 | run | run | device | 🔴 | run | 🔴 | run | 205 / 0 of 219 |
| iPhone | 🔴 | device | device | 🔴 heap | run | run | nobody | run | run | device | 🔴 | run | 🔴 | run | 6 / 0 of 201 |
| Apple Watch | 🔴 | run | run | nobody heap | nobody | run | 🔴 | run | run | device | 🔴 | run | 🔴 | run | 0 / 0 of 10 |
| Android | 🔴 | device | 🔴 | 🔴 heap | 🟢 | run | device | nobody | nobody | device | device | run | run | run | 7 / 0 of 196 |
| Wear | device | device | 🔴 | nobody heap | 🟢 | 🔴 | 🔴 | device | nobody | device | device | run | run | run | 0 / 0 of 10 |
| Windows | nobody | nobody | 🔴 | 🔴 heap | 🟢 | 🟢 | 🔴 | nobody | run | device | device | run | 🟢 | 🟢 | 2 / 0 of 204 |
| Linux | 🔴 | run | 🔴 | 🔴 heap | 🟢 | 🟢 | 🔴 | nobody | run | device | run | run | 🟢 | 🟢 | 10 / 0 of 203 |
| Safari ext. | device | device | device | nobody heap | device | nobody | nobody | device | device | device | nobody | device | device | run | 0 / 0 of 30 |
| Chrome ext. | run | nobody | nobody | nobody heap | 🟢 | 🟢 | nobody | nobody | nobody | device | nobody | run | 🟢 | 🟢 | 7 / 0 of 29 |
| Edge ext. | run | nobody | nobody | nobody heap | 🟢 | 🟢 | nobody | nobody | nobody | device | nobody | run | 🟢 | 🟢 |  |
| Firefox ext. | run | nobody | nobody | nobody heap | 🟢 | 🟢 | nobody | nobody | nobody | device | nobody | run | 🟢 | 🟢 |  |
| Wasm app | 🔴 | nobody | nobody | 🔴 heap | 🔴 | nobody | nobody | nobody | nobody | device | run | run | run | nobody | 157 / 0 of 221 |
| Extensions in Blood (Chrome, Safari) | nobody | nobody | nobody | nobody heap | nobody | nobody | nobody | nobody | nobody | nobody | nobody | nobody | nobody | nobody |  |

Columns: **F** features of the releases to 26.9; **U** moves across and back, mixed devices sync, side by side nothing fights (decision 73; ships first); **I** upgrade in place of the released app, its store read where it lies (decision 74); **S** secrets, lock, decoy, no dumps; **T** no stand-in or test door; **C** core = rust, building compiler; **P** speed and size; **L** look as the mac app; **M** massive testing; **H** real hardware; **R** store rules; **D** docs, clean build; **E** release build: one command, reproducible, no test door, one file of versions, owner's steps written; **V** re-proved on blood 0.0.27. **S** marked *heap*: the stack has not been searched with a stack of its own.

## What stands between each platform and "ready" (owner's own steps apart)

Reds first; then the open cells that need work of ours. Details and sources per cell below.

| Platform | Red | Also open |
|---|---|---|
| Mac | crash dumps written; speed over the Rust; no notices/manifest, VoiceOver unheard; no release build on main | released-device and features runs on a Mac; stress; clean build |
| iPhone | AutoFill suggestions and list; exports in `tmp`, dumps; store files; no release build | a device walk; pairing with a released app; no timing program |
| Apple Watch | no watch at setup; two calls over the Rust; notices; no release build | app build, simulator pairing, a real watch; no secret or test-door sweep |
| Android | no watch link; in-place upgrade; clipboard kept by a frozen app, pictures' wipe | a phone; look; walks; clean build |
| Wear | 32-bit build off the pin (upgrade, core, speed) | a real watch; clean build |
| Windows | released store not taken over; picture wipe patch unapplied; core speed | a PC with TPM and Hello; features and walks |
| Linux | photo of a code; released store taken over by no build; secrets; core speed | a real desktop; look; walks |
| Safari ext. | none shown | a Mac for almost everything |
| Chrome, Edge, Firefox ext. | features not all | a person in real browsers; no checks for secrets, speed, look, store form |
| Wasm app | features; a key lies unsealed in the profile, clipboard; Touch ID stand-in | no checks for upgrade, core, speed, look, testing; a real phone |

Green for the extensions under C and V means "does not apply": the zips hold no Blood code.

## Rows outside the platform table



| Row | State | What it rests on |

|---|---|---|

| Proofs are of the present sources | ❔ | The verification session: 96 of 96 at main `9be290b0` with `vulti-wip/review-verification` `1e3bd96e` (95 by one full regeneration, 110 minutes, the decoy-guards one apart). Green only once `1e3bd96e` is on main. |
| Pasted password leaves nothing | 🟢 wasm page, Linux; ❔ elsewhere | The secure session, `daa60c3b9`: page 6 of 15 before, 0 of 150 after a paste (published page of 31 December, 08:04 UTC); Linux freed blocks over 140 pastes 1 place before, 0 after; 600 of 600 after Lock clean; test red before, both broken copies caught. Not run: iPhone, Mac, Windows, arm64, a real phone. Android: emulator only, on an earlier build. |
| The core compared with the real Rust on the pinned compiler (565f42c7b, Blood 0.0.27) | ❔ part, 42 of 45 harnesses | `reports/fork/move-0.0.27/core.md` section 2 (`65bf5923`). Library whole, x86-64: 7,121,768 cases, 0 wrong, main `0cd6dad7`; arm64 of that commit not finished. Per the session on 31 December, 42 of 45 on main (the page still says 23); the three picture ones pass on `vulti-wip/picture-speed` only, and picture_gallery fails on main until its mend lands. |



What the decoy-guards proof does **not** show (`verification/cic/isolation/README.md`): isolation of the decoy from the real vault. It is a model; from the shipped source only the first statement of seven functions is read. Nothing about indistinguishability, other writes or reads, or information flow.

## What each cell rests on

### F: Features of the releases to 26.9

- run Mac: Old rows 82/86/87 since built, by code read. 205/219 built, 33 run on a Mac (reports/ledger.md). Mac agent: TEST-NOW "Mac" and extension steps on 4439.
- 🔴 iPhone: System AutoFill suggestions missing; live entry refuses the List jobs (entry.blood). iOS/shell session to build. (`reports/production/TEST-NOW.md` 5dbca7a5)
- 🔴 Apple Watch: Watch at setup is missing. Engine of 26.9 passes on Linux; the watch app with it has not been built (W4 ran, W5a not). Watch/screens sessions. (`reports/production/TEST-NOW.md` 7255c149)
- 🔴 Android: Released Android app co-signs with a watch; the Blood phone app has no watch link. No landing adds it. Android session. (`reports/production/TEST-NOW.md` 6890cae6)
- device Wear: Released 26.9 Kotlin untouched, engine cosign 132/132; wrist, distance, haptics need a real watch with a released 26.9 phone (TEST-NOW steps 1-7).
- nobody Windows: No row-by-row feature walk: reports/ledger.md has 2 of 204 built-with-evidence, rest part. Windows session on the runner. Extension comes from stores (owner).
- 🔴 Linux: Also a photo of a code is not read (TEST-NOW, 4438). No landing. Linux session. (`reports/production/TEST-NOW.md` 7498c475)
- device Safari ext.: Owner's Mac: build app with VultiSafari.appex, turn on in Safari; popup Get, Save, Generate, card, code (ext/mac.md step 12; Mac QUEUE) (`reports/ext/try-it.md` 66a24c88)
- run Chrome ext.: Part: 4438 walk Chromium 174/174 open, locked sites, other-device code 16 of 16. checks/ext/test.sh CLONE (released unit checks) not run on it; popup rows (add, languages) unshown. Extensions session (`reports/production/TEST-NOW.md` b56977fa)
- run Edge ext.: Part: 4438 walk Edge 174/174 open, locked sites, other-device code 16 of 16. checks/ext/test.sh CLONE (released unit checks) not run on it; popup rows (add, languages) unshown. Extensions session (`reports/production/TEST-NOW.md` b56977fa)
- run Firefox ext.: Part: 4438 walk Firefox 174/174 open, locked sites, other-device code 14 of 15. checks/ext/test.sh CLONE (released unit checks) not run on it; popup rows (add, languages) unshown. Extensions session (`reports/production/TEST-NOW.md` b56977fa)
- 🔴 Wasm app: 4438 page: no real-device linking, AutoFill, extension, agents, ssh; feature table (221) still has stand-in, unwalked and impossible rows. No mend (`reports/production/TEST-NOW.md` a1c6ca4d)
- nobody Extensions in Blood (Chrome, Safari): extensions session: only a plan (reports/ext/blood-plan.md); nothing built in Blood to judge

### U: Moves across and back, mixed devices sync, side by side nothing fights (decision 73; ships first)

- run Mac: Linux 27/27 each with 26.6-26.9; large-vault red mended (all runs again on 4436). Mac agent: for-devices.md U2, U3 and side by side with released app.
- device iPhone: iPhone and Mac unlocked together on 4422 (owner). Never with released app: for-devices.md U4 (pair, sync, back, side by side) on the iPhone Air.
- run Apple Watch: Stored share read and answered both ways on Linux. Run watch-apple.md entry W steps 4-5 in paired simulators (with released iPhone app).
- device Android: Android phone: released 26.9 beside ours: pair both ways, restore our backup and kit in 26.9, use both installed (android-app.md "Not done"). Emulator only showed 26.9 backup into ours.
- device Wear: Real watch + phone with released 26.9: add beside released watch app, unlock, decoy, code, remove. Shown: moves 24/24 over pipes, two emulators over virtual Bluetooth.
- nobody Windows: No released<->Blood move or sync run on Windows (engine runs are Linux). Windows session: checks/upgrade move.py on the runner beside the 26.9 installer it builds. Side by side files: 15 checks.
- run Linux: Moves 27/27 x4, two vaults 72/72, large 7/7 on Linux (upgrade/report.md). Left: released and ours running together on one desktop; share page stays "Sending" ~1 in 60 (walks session).
- device Safari ext.: Mac with released Vulti and its Safari extension beside ours: each fills for its own app; vault moves do not apply to the extension (`reports/ext/try-it.md` 66a24c88)
- nobody Chrome ext.: Vault moves do not apply. Side by side with released extension in one Chromium claimed, never run; no check. Extensions session (`reports/ext/try-it.md` 66a24c88)
- nobody Edge ext.: Vault moves do not apply. Side by side with released extension in one Edge claimed, never run; no check. Extensions session (`reports/ext/try-it.md` 66a24c88)
- nobody Firefox ext.: Vault moves do not apply. Side by side with released extension in one Firefox claimed, never run; no check. Extensions session (`reports/ext/try-it.md` 66a24c88)
- nobody Wasm app: No backup, kit or pairing run between the current module and released 26.6-26.9; linking greyed on the public page. wasm session (`reports/production/TEST-NOW.md` 15eedf49)
- nobody Extensions in Blood (Chrome, Safari): extensions session: only a plan (reports/ext/blood-plan.md); nothing built in Blood to judge

### I: Upgrade in place of the released app, its store read where it lies (decision 74)

- run Mac: Linux only (released folders opened in place 180/180 at 4436); no Swift files or keychain. Mac agent: for-devices.md U1, U7; real ids are owner:.
- device iPhone: Own build over own build kept the vault (4422). Over released app needs its ids and signing (owner:); meanwhile U4 in simulator: released Swift app files.
- run Apple Watch: Run watch-apple.md entry W step 5: Rust watch app, Blood over it, back, in simulator. On a watch needs released id and team (owner:).
- 🔴 Android: Update would switch AutoFill off; core/released.blood (released store) called by no build; x86-64 missing. Manifest still names .Fill/.Passkeys. Android session. (`reports/production/as-update.md` 77ff60df)
- 🔴 Wear: Released watch ships armeabi-v7a; no pinned-compiler 32-bit build. 64-bit upgrade and back 16/16 on emulators. Targets/Wear session. owner: app id, key. (`reports/wear/release.md` c8e89e82)
- 🔴 Windows: MSI now exists (upgrade code from env); the store take-over is missing. Windows session. (`reports/production/windows.md` a11b4943)
- 🔴 Linux: Released store opens 43/43 only by code no build calls; package/folder names are constants (as-update.md). Linux session. (`reports/upgrade/report.md` 5772deb9)
- device Safari ext.: Mac: released 26.9 app updated in place (REPLACES_RELEASED=yes), its Safari extension still on and filling. No run (`reports/ext/try-it.md` 66a24c88)
- nobody Chrome ext., Edge ext., Firefox ext.: Store update of released 26.9 extension under its ids is planned, no check and no run. Extensions + upgrade sessions (`reports/production/as-update.md` 77ff60df)
- nobody Wasm app: does not apply: there is no released browser app to replace; own older vaults open (demo.md 4438). No report says it does not apply
- nobody Extensions in Blood (Chrome, Safari): extensions session: only a plan (reports/ext/blood-plan.md); nothing built in Blood to judge

### S: Secrets, Lock, decoy, no dumps

- 🔴 Mac: No crash handler in the Mac app on main, so .ips dumps are written (decision 63). Delete-vault copy mended 484cc674 (Linux only); stacks not searched. (`reports/handoff/ios/QUEUE.md` 6d8b9125)
- 🔴 iPhone: S5: .ListClear still refused on a live phone (entry.blood). S4 tmp exports unchanged; no crash handler (crash-1.md). iOS/secure sessions. (`reports/review-2026-12-30/secure.md` 4d36532d)
- nobody Apple Watch: Freed blocks and stack 0 on Linux for the calls (move-0.0.27/watch.md). No check of the watch app memory, disk, logs: watch session to write.
- 🔴 Android: Frozen/ended app keeps the clipboard; mend not in 4439, not landed. Picker-lock and dumps reds are mended. pkg/image secret callers.patch also unapplied. (`reports/production/TEST-NOW.md` cff098ac)
- nobody Wear: Core memory search clean (arm64); no search of watch disk, logcat or dumps of the built app. Wear session (emulator).
- 🔴 Windows: Not mended: pictures_win.blood still calls plain png_encode; blood/ui_secure/pictures/callers.patch unapplied though pin has the codecs. Windows/secure session. (`reports/review-2026-12-30/secure.md` 4d36532d)
- 🔴 Linux: Unmended (3 of 8 new keys). Dump and keyring reds mended (no_dumps_linux.c, identity.py). callers.patch for pictures also unapplied. (`reports/production/TEST-NOW.md` 78f109a8)
- nobody Safari ext.: No search of Safari extension storage, logs or socket traffic for secrets on current code; no check. Secure session
- nobody Chrome ext., Edge ext., Firefox ext.: No search of extension storage, memory, clipboard or console against released 26.9; no check. Secure session
- 🔴 Wasm app: Paste residue mended (0 left, 4438), but the key sealing the kept files and device keys lies unsealed in the profile; clipboard can keep a secret (`reports/web/demo.md` 96b04d94)
- nobody Extensions in Blood (Chrome, Safari): extensions session: only a plan (reports/ext/blood-plan.md); nothing built in Blood to judge

### T: No stand-in or test door

- run Mac: release/gate.sh IR 0 of 46 (release/green, Linux). No built Mac app of current main swept: check.py and switches.py on a Mac; release/build.sh mac not on main.
- run iPhone: Script reads now behind VB_DRIVE (simulator). No built iPhone app of main swept: release/check.py on the device .app; no release/build.sh ios yet.
- nobody Apple Watch: None found by reading only; release/check.py has no watch kind. Release + watch sessions: add it and sweep VultiWatch.app.
- 🟢 Android: release/build.sh android at 516df56c (4439); keystore identity (tests/network.sh) mends the plain file. (`reports/production/TEST-NOW.md` cff098ac)
- 🟢 Wear: 4438, main 7c86390a; exports held to the 701 names. The 32-bit file is test-only and not a release build. (`reports/production/TEST-NOW.md` b8e18440)
- 🟢 Windows: Release build x64 and arm64 on 0.0.27; identity sealed by DPAPI. Plain-file red mended. TEST packages keep stand-in keys by design. (`reports/production/windows.md` 4d0684da)
- 🟢 Linux: x86-64 release build 0 of 52, 0 faults, switches write 0 bytes. arm64 package of 4438: TEST-NOW says check 0. (`reports/production/release.md` 12ad6824)
- device Safari ext.: Mac: release/build.sh mac then release/check.py over the .appex; no Apple release build has ever run (`reports/ext/try-it.md` 66a24c88)
- 🟢 Chrome ext., Edge ext., Firefox ext.: Release check 0 of 52 on the 4438 zips (main 7c86390a); no blood/ext change since (`reports/production/TEST-NOW.md` 2d12badf)
- 🔴 Wasm app: Published app stands in for Touch ID (always yes); a browser has none. Release check itself is 0. owner: accept for an experiment or gate it (`reports/web/demo.md` ec1ae1f6)
- nobody Extensions in Blood (Chrome, Safari): extensions session: only a plan (reports/ext/blood-plan.md); nothing built in Blood to judge

### C: Core = Rust, building compiler

- run Mac: Core 0 wrong on Linux x86-64/arm64 by the pin; nothing run on an Apple system on 0.0.27. Mac agent: mac/differential/run.sh on the Mac.
- run iPhone: Nothing of the core run on an Apple system on 0.0.27. iOS agent: the 24 parts in the iOS simulator (fork ios-core.md on vulti/targets).
- run Apple Watch: arm64_32 all 24 parts 1,780,458 cases 0 wrong, emulated (826127a6); arm64 0.0.27 on Linux. Owed: on watchOS simulator (ios-core.md), iOS agent.
- run Android: No core differential for the android-arm64 library on the pin (linux aarch64 and Wear calls only). Run mac/blood-ffi/build.sh --target android-arm64, cases under Android libc (as checks/wear/arm.sh).
- 🔴 Wear: 32-bit core is not on the pinned compiler. arm64: 503,836 cases 0 wrong. Targets session: land armv7 in the pin. (`reports/production/TEST-NOW.md` b8e18440)
- 🟢 Windows: Real Windows x64 and arm64, pin 565f42c7. (`reports/production/windows.md` 1a336828)
- 🟢 Linux: Pin 565f42c7: 7.1M cases x86-64 and arm64, 0 wrong; slow gate core 348/0 and 24 harnesses 285/0. (`reports/fork/move-0.0.27/core.md` 566b3583)
- nobody Safari ext.: does not apply: Blood part is a socket relay with no core crypto; no report says so (`reports/ext/report.md` 8820301d)
- 🟢 Chrome ext., Edge ext., Firefox ext.: does not apply: the extension zips hold no Blood code, so no core (`reports/production/TEST-NOW.md` 429d47ec)
- nobody Wasm app: Only xchacha and p256 ran under node/Chromium (older compiler); no whole core-vs-Rust differential on wasm32 with 565f42c7. Core session
- nobody Extensions in Blood (Chrome, Safari): extensions session: only a plan (reports/ext/blood-plan.md); nothing built in Blood to judge

### P: Speed and size

- 🔴 Mac: Mac, 0.0.23: newLogin 1.23, hide about 1.1 of Rust; Linux 0.0.27 still 7 rows over (core.md). No later mend or Mac run. (`reports/handoff/mac/speed-mac-6.md` 865f1765)
- nobody iPhone: No iPhone timing or released-app comparison; no program for it (speed-of-work/where-it-is-slow.md). Speed session to write, iOS agent to run on the iPhone Air.
- 🔴 Apple Watch: Two of 16 Swift-side calls over Rust (Linux, 0.0.22); no quiet Mac or watch run since. 0.0.27 timed three calls only, all under. (`reports/production/watch-apple.md` 8faab6df)
- device Android: arm64 phone: cold start, unlock, 1,000 logins, frames, beside released (android-app.md step 9). No Android speed table exists; emulator shows none.
- 🔴 Wear: 32-bit calls over the Rust. arm64 meets (21 of 22, packSummary first call accepted; app 4.2 MB against 9.1). Instructions only, no watch time. (`reports/production/watch-wear.md` aff017a8)
- 🔴 Windows: Core rows still over the Rust (x64, arm64), no mend landed. App start, size beat released. Core session. (`reports/production/windows.md` 4d0684da)
- 🔴 Linux: Core rows over the Rust, no mend. Start-screen CPU red mended; app beats released on start, get, save, size. Core session. (`reports/fork/move-0.0.27/core.md` 0cfad983)
- nobody Safari ext.: No Safari timing or appex size beside released extension on current code; on a Mac. Speed-of-work + Mac agent
- nobody Chrome ext., Edge ext., Firefox ext.: No speed timing beside released 26.9; zip 98,846 B vs released 91,151 (ext/report.md). Speed-of-work session (`reports/production/TEST-NOW.md` b56977fa)
- nobody Wasm app: Module 10.0 MB; 3 s stalls with 1,000 logins; no released wasm app and no timing against the Rust on wasm. Speed-of-work + wasm (`reports/web/demo.md` 3d01f8f9)
- nobody Extensions in Blood (Chrome, Safari): extensions session: only a plan (reports/ext/blood-plan.md); nothing built in Blood to judge

### L: Look as the Mac app

- run Mac: Thin words: ui-text is in pinned toolkit 7877893d (move-0.0.27/toolkit.md), never pictured. Mac agent: render.md 5k/5l and pictures beside Swift app on 4439.
- run iPhone: No current iPhone pictures beside the Mac app. iOS agent: simulator pictures of 4439 (light, dark, large text), then owner on the iPhone.
- run Apple Watch: Released SwiftUI in red (cb56c259e), never built or seen. iOS agent: W4 icon check and W5a, then simulator pictures.
- nobody Android: No picture comparison with the Mac Blood screens (android-app.md "Not done"). Android session: capture screens and lay beside Mac.
- device Wear: Real round watch: released screens with the red icon and signs, beside released. Only emulator pictures.
- nobody Windows: No picture comparison with the Mac Blood screens. Windows session: capture on the runner (screenshots now allowed) and lay beside Mac.
- nobody Linux: No picture comparison with the Mac Blood screens. Linux session: capture X11/Wayland screens and lay beside Mac.
- device Safari ext.: Mac: open our popup beside the released one in Safari and compare; never seen in Safari (`reports/ext/try-it.md` 66a24c88)
- nobody Chrome ext., Edge ext., Firefox ext.: Released popup page, recoloured red (18a6f2a0); no picture comparison with released popup on any check. Extensions session
- nobody Wasm app: Text-fit checks pass on 4438 (looks.cjs), Mac app screens; no picture comparison with released Mac app. UI/wasm session (`reports/web/demo.md` 3d01f8f9)
- nobody Extensions in Blood (Chrome, Safari): extensions session: only a plan (reports/ext/blood-plan.md); nothing built in Blood to judge

### M: Massive testing

- run Mac: Gate, walks, fuzz are Linux (slow gate whole on 666d275e). Mac agent: 2-3 real devices, checks/net/two, large-vault.sh; full disk/kill on a Mac has no script.
- run iPhone: blood test app --release 68/68 on 30 Dec (branch, 0.0.25); Linux gate covers entry. Run on current main; 2-3 devices, bad network, kill on the iPhone.
- run Apple Watch: Linux engine 645 checks, 36/36 broken caught. Run entry W step 3 (harness 10 times) and 4; drop/kill/bad radio on a watch has no script.
- nobody Android: Shown: 61 scripts on the emulator, two-device walk. No full disk, killed mid-save or bad-network check of the Android shell. Android session.
- nobody Wear: No fuzz, bad-network, full-disk or killed-mid-save run of the watch app; moves and two-emulator walks only. Wear session.
- run Windows: Workflow (cases, scripts 520, installers, dead disk) last whole green on 4436: rerun on current build. No walks, fuzz, two-PC, bad-network or kill run on Windows.
- run Linux: Slow gate green on 4436, not run on 4438; release/green still at 4424; walks, fuzz, 2-3 devices shown. No killed-mid-save check found (nobody). Rerun slow.sh on the candidate.
- device Safari ext.: Mac: the site walk has no Safari driver; by hand including app quit (ext/mac.md step 12). No walk, fuzz or kill run in Safari (`reports/ext/try-it.md` 66a24c88)
- nobody Chrome ext., Edge ext., Firefox ext.: Part: 174 sites, two vaults 12/12, code from 2nd device. No app killed/unreachable, bad network or full disk run for the extension; no JS fuzz. Fuzz/ext sessions (`reports/production/TEST-NOW.md` b56977fa)
- nobody Wasm app: Part: 4438 781+81+24 checks, drops 383, app 548, two devices in page, 1,000 logins. No tab killed mid-save, full quota or bad network run (`reports/web/demo.md` 3d01f8f9)
- nobody Extensions in Blood (Chrome, Safari): extensions session: only a plan (reports/ext/blood-plan.md); nothing built in Blood to judge

### H: Real hardware

- device Mac: Owner's Mac runs 4427 (0.0.27), owner earlier "all works"; no counts. Install 4439, do TEST-NOW "Mac, Check first" and write each result. (`reports/production/TEST-NOW.md` 8ad26f84)
- device iPhone: iPhone Air runs 4427 (0.0.27); only "unlocked" reported. Install 4439, do TEST-NOW "iPhone, Check first" (10 points) and write results. (`reports/production/TEST-NOW.md` 8ad26f84)
- device Apple Watch: No physical watch seen by the Mac. Pair the owner's watch (Developer Mode), run TEST-NOW W5, W6 and its 10 checks. owner: yes to registering. (`reports/production/TEST-NOW.md` 24644ee2)
- device Android: arm64 phone: android-app.md steps 1-10 with a test vault; the 4439 arm64 files have been started by nobody.
- device Wear: Real Wear OS watch: reports/wear/watch-entry.md and TEST-NOW Wear steps; nobody has run it on one.
- device Windows: Windows 11 PC with TPM and Hello: release build makes a vault, camera, Wi-Fi, graphics card, SmartScreen (needs-windows.md).
- device Linux: A real Linux PC with GNOME/KDE, graphics driver, camera, polkit, keyring; arm64 machine; a Fedora. (Decision 60 makes cloud machines the target: owner may waive.)
- device Safari ext.: Owner's Mac (and macOS Safari profile without released extension): ext/mac.md steps 8-13 (`reports/ext/try-it.md` 66a24c88)
- device Chrome ext.: Load 4438+ zip in real Chrome/Brave on the owner's Mac or a PC; Get, Save, code, lock. Only Brave run (30 Dec, pre-0.0.27, chrome-try.md)
- device Edge ext.: A person loads the zip in Edge on a real Windows PC (or Mac) with the app of same build; Get, Save, code, lock
- device Firefox ext.: A person loads the add-on in Firefox on a real computer with the app of same build; Get, Save, code, lock
- device Wasm app: A person opens app.html on a real computer, a phone, and Safari; make vault, reload, unlock, backup and restore (`reports/production/TEST-NOW.md` 15eedf49)
- nobody Extensions in Blood (Chrome, Safari): extensions session: only a plan (reports/ext/blood-plan.md); nothing built in Blood to judge

### R: Store rules

- 🔴 Mac: apple-store manifest wired into no build; Mac bundle carries no notices; no VoiceOver heard. No later mend for Mac. (`reports/production/store-rules.md` 85b7c870)
- 🔴 iPhone: No privacy manifest in the build, no notices, no VoiceOver run; only radio usage texts take apple-store strings. __getdirentries64 not rechecked. (`reports/production/store-rules.md` 85b7c870)
- 🔴 Apple Watch: Released manifest and texts are in the target; no third-party notices carried; no accessibility evidence. Release/watch sessions. (`reports/production/store-rules.md` 85b7c870)
- device Android: TalkBack on a phone (mended tree: 85 screens by script). Notices now in assets; release check requires them. owner: Play forms.
- device Wear: TalkBack on a watch. Notices are in assets (wear.sh refuses without them); no page shows them on the watch. owner: Play forms, 32-bit.
- device Windows: Narrator, keyboard and high contrast on a PC. Notices now installed (installer.nsi). owner: signing/SmartScreen.
- run Linux: Notices now in packages (release check 0 faults). a11y.py 40/40 was on 0.0.25: rerun checks/linux/a11y.py on the 0.0.27 package. No Orca heard.
- nobody Safari ext.: Probe build still in mac/ui-shell/extensions/build.sh; privacy manifest and popup reader check of appex unshown. Mac + store sessions (`reports/production/store-rules.md` 85b7c870)
- nobody Chrome ext., Edge ext., Firefox ext.: Notices in packages (0abc1ff0). Popup never tried with a screen reader, no check; owner: store forms, host-permission justification (`reports/production/store-rules.md` 85b7c870)
- run Wasm app: Licence red mended for the archive (0abc1ff0: NOTICE, THIRD-PARTY-NOTICES); run release/check.py on it; published page has LICENSES.txt only. No screen reader run
- nobody Extensions in Blood (Chrome, Safari): extensions session: only a plan (reports/ext/blood-plan.md); nothing built in Blood to judge

### D: Docs, clean build

- run Mac: README/compiler reds mended (31140ce9 scripts/check.sh, 13a8dcf8; Linux only). No app build from a clean Mac: scripts/test-now/mac.sh on a fresh machine or user.
- run iPhone: README/compiler reds mended for libraries (31140ce9, 13a8dcf8). scripts/test-now/iphone.sh has not run to its end on a Mac: iOS agent, clean checkout.
- run Apple Watch: TEST-NOW W0-W4 ran on the Mac (W2 part failed, script mended since). Run W0-W5a whole from a clean checkout: iOS agent.
- run Android: Follow release/README on a fresh machine for android; README-fails and three-compilers reds (30 Dec) mended (87117aba one-compiler) but no clean-machine run since.
- run Wear: Build by release/build.sh wear on a fresh machine from the docs; needs a released-app checkout and Gradle. Never shown.
- run Windows: Follow release/README + windows/pkg/toolchain/get.sh on a fresh machine; workflow builds from pins but the docs have not been followed clean.
- run Linux: Follow release/README on a fresh machine; same bytes on two set-up machines shown. Symbol-font and pin reds mended (87117aba).
- device Safari ext.: Mac: follow ext/mac.md Build from a clean checkout; its steps still name 3f6bfc16 clone and were not run whole (`reports/ext/try-it.md` 66a24c88)
- run Chrome ext., Edge ext., Firefox ext.: Docs exist (TEST-NOW "Extensions", blood/ext/browser.md); not followed on a clean machine, only clean checkouts. Release session (`reports/production/try-it.md` e707d6a1)
- run Wasm app: Follow demo.md "Build it" / release/build.sh wasm on a clean machine; README still says 0.0.22. Release + wasm sessions
- nobody Extensions in Blood (Chrome, Safari): extensions session: only a plan (reports/ext/blood-plan.md); nothing built in Blood to judge

### E: Release build: one command, reproducible, no test door, one file of versions, owner's steps written

- 🔴 Mac: release/build.sh on main has no mac; rehearsal is on vulti-wip/release-apple, 4 of 37 files differed. Release session + Mac agent land it. owner: signing. (`reports/production/release.md` 404d2956)
- 🔴 iPhone: No ios in release/build.sh on main; no release build of the iPhone app ever. Release session + iOS agent. owner: profiles, signing. (`reports/production/release.md` 404d2956)
- 🔴 Apple Watch: No release build for the watch; only hand steps W0-W6. Release + watch sessions. owner: signing. (`reports/production/try-it.md` 2e9b0ace)
- run Android: One command and check green (4439); same-bytes only shown on 0.0.25. Run release/build.sh android twice from two clones on the pin. owner: signing.
- run Wear: release/build.sh wear ends 0 (4438); same bytes twice only on 0.0.25. Run twice on the pin; release-steps.md still has no Wear steps (Wear/release session).
- 🟢 Windows: One command, EXE and MSI same bytes on two machines (3733c8613), pins in release/pins, steps in release-steps.md W. owner: signing. (`reports/production/windows.md` 4d0684da)
- 🟢 Linux: x64 one command, same bytes, check 0, release/pins, release-steps.md L. arm64 built once, not compared. owner: package signing. (`reports/production/release.md` 12ad6824)
- device Safari ext.: Mac: release/build.sh mac twice with the appex; not shown (release.md). owner: signing, notarizing (`reports/ext/try-it.md` 66a24c88)
- 🟢 Chrome ext., Edge ext., Firefox ext.: One command, same bytes, check clean; steps in release-steps.md B. owner: store ids, Mozilla signing, upload (`reports/production/TEST-NOW.md` 2d12badf)
- run Wasm app: release/build.sh wasm twice, not a rehearsal, on 4438+ and report sums; twice-same shown only on a 0.0.27 candidate. No wasm step in release-steps.md (`reports/web/demo.md` 8676ccd1)
- nobody Extensions in Blood (Chrome, Safari): extensions session: only a plan (reports/ext/blood-plan.md); nothing built in Blood to judge

### V: Re-proved on Blood 0.0.27

- run Mac: 42 of 45 harnesses on main (ledger); gallery mend 039b3761 since. All 45 and the Mac library on an Apple system owed: mac/differential/run.sh.
- run iPhone: 42 of 45 harnesses on main; nothing on iOS by 0.0.27. iOS agent: core parts in simulator (ios-core.md); session: all 45.
- run Apple Watch: Linux/emulation on 0.0.27: cases, engine 1,098 checks, 36/36 broken (watch.md). Not on watchOS: simulator run; watch/speed.sh.
- run Android: App, 61 scripts on the pin (4439) and suite 849/850 on 0.0.27; core differential for the Android library and engine checks not rerun on 565f42c7.
- run Wear: Cases, residue, ct on 0.0.27 (0dda65b3, same library bytes). 26.9 engine tests were on 0.0.25: rerun checks/wear/engine.sh on 565f42c7.
- 🟢 Windows: Whole Windows table on 565f42c7/toolkit 7877893d: installs 55/55, scripts 520, keys 27/42. (`reports/production/windows.md` 1a336828)
- 🟢 Linux: Core on the pin both arches; app suite 920/920 and linux checks on 565f42c7 (production/linux.md). (`reports/fork/move-0.0.27/core.md` 566b3583)
- run Safari ext.: Run blood/ext/safari tests and build the appex on 565f42c7; no report on 0.0.27 (`reports/ext/report.md` 8820301d)
- 🟢 Chrome ext., Edge ext., Firefox ext.: does not apply: no Blood code in the zips (4438 walk was against the 0.0.27 app) (`reports/production/TEST-NOW.md` 429d47ec)
- nobody Wasm app: Part: 4438 suites on 0.0.27, 0 bad; code by LLVM 18.1; core not re-proved on wasm32. Core + wasm sessions (`reports/web/demo.md` 3d01f8f9)
- nobody Extensions in Blood (Chrome, Safari): extensions session: only a plan (reports/ext/blood-plan.md); nothing built in Blood to judge

### K: Stack searched with a stack of its own

- nobody Mac, iPhone, Apple Watch, Android, Wear, Windows, Linux, Safari ext., Chrome ext., Edge ext., Firefox ext., Wasm app, Extensions in Blood (Chrome, Safari): not judged
