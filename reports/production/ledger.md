# Towards production: the bar, platform by item

Built by `checks/ledger/production.py` from main 01c40996 (2027-01-01T08:42:37+00:00); do not edit. The bar is point 4 of `BRIEF.md`, plus the release-build (E) and 0.0.27 (V) columns. Nothing here says ready, secure, verified or equivalent.

🟢 a report shows the whole item ran there, with counts. 🔴 a report shows it failing or missing. **run**: a check exists and has not been run or reported there. **device**: needs a device (which and what: below). **nobody**: no check or no owner of one (who should: below). **as released**: the released app has it alike and decision 55 keeps it. Column **E** is the owner's: shown, not counted. The extensions rewritten in Blood are a plan and no condition: left out. 

**45 green, 3 as released, 23 red, 39 run, 39 device, 7 nobody.**

## Where we stand on the six steps (decision 77)

| Step | Cells | 🟢 | 🔴 | open |
|---|---|--:|--:|--:|
| 1. Main green | gate | met at `658cd59e`; 1537 commits outside reports and checks since | | |
| 2. Pins to Blood 0.0.27 (compiler suite, core re-proof) | C, V | 15 | 2 | 7 |
| 3. Upgrade and mixed-fleet runs committed | U, I | 6 | 5 | 13 |
| 4. Release check green per platform | T | 7 | 1 | 4 |
| 5. Separate apps first | F, U, S, T, C, P, L, M, H, R, D, V | 42 | 19 | 80 |
| 6. Upgrade in place | I, H | 3 | 4 | 17 |

**Current step: 2. Pins to Blood 0.0.27 (compiler suite, core re-proof)** (the first whose cells are not all green).

**The three largest blockers of step 2 (pins to 0.0.27):**

1. Android, the Apple builds and wasm have no reported re-proof on the pin (cells C and V read "run").
2. Wear's 32-bit library is not on the pinned compiler.
3. Three picture harnesses pass on a branch only (all 45 passed on x86-64; 42 on main).

| Platform | F | U | I | S | T | C | P | L | M | H | R | D | E | V | Rows built / fully evidenced |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| Mac | run | device | device | run heap | run | run | run | run | run | device | device | run | 🔴 | run | 205 / 0 of 219 |
| iPhone | 🔴 | device | device | 🔴 heap | run | run | run | device | run | device | device | run | 🔴 | run | 6 / 0 of 201 |
| Apple Watch | 🔴 | run | run | run heap | run | run | run | 🟢 | run | device | device | run | 🔴 | run | 0 / 0 of 10 |
| Android | 🔴 | device | 🔴 | 🔴 heap | 🟢 | 🟢 | device | run | nobody | device | device | run | 🟢 | 🟢 | 7 / 0 of 196 |
| Wear | device | device | 🔴 | run heap | 🟢 | 🔴 | 🔴 | 🟢 | run | device | device | 🟢 | 🟢 | 🟢 | 0 / 0 of 10 |
| Windows | run | run | 🔴 | run heap | 🟢 | 🟢 | run | run | run | device | device | 🟢 | 🟢 | 🟢 | 2 / 0 of 204 |
| Linux | 🔴 | 🔴 | 🔴 | 🔴 heap | 🟢 | 🟢 | run | device | 🔴 | device | device | run | 🟢 | 🟢 | 10 / 0 of 203 |
| Safari ext. | device | device | device | nobody heap | device | nobody | nobody | 🟢 | device | device | device | device | device | 🟢 | 0 / 0 of 30 |
| Chrome ext. | 🟢 | 🟢 | 🟢 | as released heap | 🟢 | 🟢 | 🔴 | 🟢 | 🟢 | device | device | 🟢 | 🟢 | 🟢 | 7 / 0 of 29 |
| Edge ext. | 🟢 | 🟢 | 🟢 | as released heap | 🟢 | 🟢 | 🔴 | 🟢 | 🟢 | device | device | 🟢 | 🟢 | 🟢 |  |
| Firefox ext. | 🟢 | 🟢 | 🟢 | as released heap | 🟢 | 🟢 | 🔴 | 🟢 | 🟢 | device | device | 🟢 | 🟢 | 🟢 |  |
| Wasm app | 🔴 | nobody | nobody | 🔴 heap | 🔴 | 🔴 | 🔴 | run | nobody | device | run | run | run | 🟢 | 157 / 0 of 221 |

Columns: **F** features of the releases to 26.9; **U** moves across and back, mixed devices sync, side by side nothing fights (decision 73; ships first); **I** upgrade in place of the released app, its store read where it lies (decision 74); **S** secrets, lock, decoy, no dumps; **T** no stand-in or test door; **C** core = rust, building compiler; **P** speed and size; **L** look as the mac app; **M** massive testing; **H** real hardware; **R** store rules; **D** docs, clean build; **E** owner's steps: release build, signing, store files (shown, not counted); **V** re-proved on blood 0.0.27. **S** marked *heap*: the stack has not been searched with a stack of its own.

## What stands between each platform and "ready" (owner's own steps apart)

Reds first; then the open cells that need work of ours. Details and sources per cell below.

| Platform | Red | Also open |
|---|---|---|
| Mac | speed not timed again | released-device and features runs on a Mac; stress; clean build |
| iPhone | AutoFill suggestions and list; exports in `tmp` | a device walk; pairing with a released app; timing not run |
| Apple Watch | watch app with the new core not built | app build, simulator pairing, a real watch; secrets and test-door checks not run on a built app |
| Android | no watch link; in-place upgrade; clipboard kept by a frozen app, pictures' wipe | a phone; look; walks; clean build |
| Wear | 32-bit build off the pin (upgrade, core, speed) | a real watch; clean build |
| Windows | released store not taken over (not owed now, decision 77) | a PC with TPM and Hello; features and walks |
| Linux | photo of a code; released store taken over by no build; secrets | a real desktop; look; walks |
| Safari ext. | none shown | a Mac for almost everything (steps in `reports/ext/bar.md`) |
| Chrome, Edge, Firefox ext. | download 8 % larger | nobody has used a screen reader; stores not run (owner); the 4447 app itself not walked |
| Wasm app | features; a key lies unsealed in the profile, clipboard; Touch ID stand-in | no checks for upgrade, core, speed, look, testing; a real phone |

Green for the extensions under C and V means "does not apply": the zips hold no Blood code.

**Who has the red rows** (sent 31 December): Mac and iPhone crash dumps: crash session. iPhone exports and AutoFill: shell. Notices: third-party session. Android, Windows, Linux, wasm, Wear, watch: their sessions. Core speed: core session. Release builds and signing: the owner's column.

## Rows outside the platform table



| Row | State | What it rests on |

|---|---|---|

| Proofs are of the present sources | ❔ | The verification session: 96 of 96 at main `9be290b0` with `vulti-wip/review-verification` `1e3bd96e` (95 by one full regeneration, 110 minutes, the decoy-guards one apart). Green only once `1e3bd96e` is on main. |
| Pasted password leaves nothing | 🟢 wasm page, Linux; ❔ elsewhere | The secure session, `daa60c3b9`: page 6 of 15 before, 0 of 150 after a paste (published page of 31 December, 08:04 UTC); Linux freed blocks over 140 pastes 1 place before, 0 after; 600 of 600 after Lock clean; test red before, both broken copies caught. Not run: iPhone, Mac, Windows, arm64, a real phone. Android: emulator only, on an earlier build. |
| The core compared with the real Rust on the pinned compiler (565f42c7b, Blood 0.0.27) | 🟢 x86-64 and arm64 (qemu); ❔ Apple systems | `reports/fork/move-0.0.27/core.md` (`f9f6830c2`): main `50bffda7e`, 7,121,768 cases on each, 24 parts, two seeds, both back ends, 0 wrong; 45 of 45 harnesses on main. wasm32: 2 wrong from the host's powf. Memory search on arm64 under qemu (`7bf151dae`): 15 programs on both back ends, nothing left behind; emergency key 6 of 6 each. The reader beside moving memory is not proven on arm64 (qemu faults). |



What the decoy-guards proof does **not** show (`verification/cic/isolation/README.md`): isolation of the decoy from the real vault. It is a model; from the shipped source only the first statement of seven functions is read. Nothing about indistinguishability, other writes or reads, or information flow.

## Accessibility, input, text, languages (the accessibility session's lines, `reports/ui/ledger-ui.md`)

| Platform | Accessibility | Input | Text | Languages |
|---|---|---|---|---|
| Mac | device | device | 🟢 | 🟢 |
| iPhone | device | device | run | device |
| Apple Watch | device | device | device | 🟢 |
| Android | device | device | 🟢 | 🟢 |
| Wear | device | device | device | 🟢 |
| Windows | device | device | device | device |
| Linux | device | device | 🟢 | run |
| Safari ext. | device | 🟢 | 🟢 | 🟢 |
| Chrome ext. | device | 🟢 | 🟢 | 🟢 |
| Edge ext. | device | 🟢 | 🟢 | 🟢 |
| Firefox ext. | device | 🟢 | 🟢 | 🟢 |
| Wasm app | device | device | 🟢 | 🟢 |

- Mac, accessibility: device; VoiceOver on, first page to a copied password (`reports/handoff/mac/ui/a11y-owner.md`, C). A script on a Mac: 24 of 24
- Mac, input: device; a Mac with a Japanese, a Korean and a Chinese input source switched on; nothing was typed there yet
- iPhone, accessibility: device; an iPhone, VoiceOver on, first page to a copied password
- iPhone, input: device; an iPhone: typing, Japanese keyboard, paste, hold, pinch
- iPhone, text: run; the simulator, iOS queue 66
- iPhone, languages: device; simulator is enough: set German and Japanese, look at the first page and at the camera's question
- Apple Watch, accessibility: device; a watch: VoiceOver over the released SwiftUI screens
- Apple Watch, input: device; a watch: crown and dictation
- Apple Watch, text: device; a watch: largest text
- Android, accessibility: device; a phone, TalkBack on, step 8 of `reports/production/android-app.md`. The tree is there now and is checked on 85 screens
- Android, input: device; a phone: other keyboards, typing by voice
- Wear, accessibility: device; a watch, TalkBack over the released screens
- Wear, input: device; a watch: crown, round screen
- Wear, text: device; a watch: largest text
- Windows, accessibility: device; a PC, Narrator over the first page (`reports/windows/on-a-pc.md`)
- Windows, input: device; a PC, Microsoft's Japanese and Chinese input; the keyboard alone
- Windows, text: device; a PC at 100, 150 and 200 %
- Windows, languages: device; a PC set to German: the first page; the way there is read and tested with "de-DE"
- Linux, accessibility: device; a desktop with Orca. `a11y.py`: 25 of 25
- Linux, input: device; IBus or Fcitx on Wayland. Typing by script: `daily.py`, 89 of 89 on X11 and Wayland
- Linux, languages: run; `vault.py` once with LANG=de_DE
- Safari ext., accessibility: device; any computer, a reader over the popup with an app behind it
- Chrome ext., accessibility: device; any computer, a reader over the popup with an app behind it
- Edge ext., accessibility: device; any computer, a reader over the popup with an app behind it
- Firefox ext., accessibility: device; any computer, a reader over the popup with an app behind it
- Wasm app, accessibility: device; VoiceOver with Safari; the member's row is told now
- Wasm app, input: device; a phone's keyboard on the page; Chromium by script is green
- Windows, L: device; what is handed over to be drawn is the Mac's in 562 (Linux) and 608 (Windows) of 744 views, the rest are the system's own rows and words; a picture of four pages beside the Mac's is owed
- Mac, R: device; a build on a Mac: the notices are in the bundle; VoiceOver once
- iPhone, R: device; a build on a Mac: manifest and notices in the app and its extensions; `nm -u` names no __getdirentries64; VoiceOver once
- Linux, R: device; the reds of 30 December are mended (notices in every package, the Wayland protocols named, Android's reader tree); a screen reader once on each
- Apple Watch, R: device; Wear: notices are in the package; a reader once. Watch: whether its package carries the notices was not looked at
- Wasm app, R: device; no store takes it; the licence files are on the page; a reader once

## What each cell rests on

### F: Features of the releases to 26.9

- run Mac: Mac queue 178 (Mac offline since 31 Dec 20:35). Old rows 82/86/87 since built, by code read. 205/219 built, 33 run on a Mac (reports/ledger.md). Mac agent: TEST-NOW "Mac" and extension steps on 4439.
- 🔴 iPhone: AutoFill list jobs: built on vulti-wip/phone-list 4a237ee6f (shell), not on main, not tried on a phone. (`reports/production/TEST-NOW.md` 5dbca7a5)
- 🔴 Apple Watch: setup with a watch is in the iPhone app (1,024 tests); the watch app with this core is not built (W5a, Mac). (`reports/production/watch-apple.md` 06f05b19)
- 🔴 Android: Released Android app co-signs with a watch; the Blood phone app has no watch link. No landing adds it. Android session. (`reports/production/TEST-NOW.md` 6890cae6)
- device Wear: Released 26.9 Kotlin untouched, engine cosign 132/132; wrist, distance, haptics need a real watch with a released 26.9 phone (TEST-NOW steps 1-7).
- run Windows: 204 rows: 165 tests all well, 12 with one test for another system, 27 without (15 have a window, script or program, 12 nothing); not a walk by hand. (`reports/windows/rough.md` bed7ce6d)
- 🔴 Linux: Also a photo of a code is not read (TEST-NOW, 4438). No landing. Linux session. (`reports/production/TEST-NOW.md` 7498c475)
- device Safari ext.: Owner's Mac: build app with VultiSafari.appex, turn on in Safari; popup Get, Save, Generate, card, code (ext/mac.md step 12; Mac QUEUE) (`reports/ext/try-it.md` 66a24c88)
- 🟢 Chrome ext., Edge ext., Firefox ext.: 98/98 released unit checks, 174 sites in each, popup in 11 languages; files on main (17cc68eca) as measured. (`reports/ext/bar.md` e36f1cbd)
- 🔴 Wasm app: Judged on vulti-wip/wasm-rows 5516136c3 (not on main): experiment, for test vaults, as its honest end. (`reports/production/TEST-NOW.md` a1c6ca4d)

### U: Moves across and back, mixed devices sync, side by side nothing fights (decision 73; ships first)

- device Mac: device, owner present: it touches the released app on the owner's Mac (side by side; its folder read in place). Linux part shown.
- device iPhone: iPhone and Mac unlocked together on 4422 (owner). Never with released app: for-devices.md U4 (pair, sync, back, side by side) on the iPhone Air.
- run Apple Watch: Stored share read and answered both ways on Linux. Run watch-apple.md entry W steps 4-5 in paired simulators (with released iPhone app).
- device Android: Android phone: released 26.9 beside ours: pair both ways, restore our backup and kit in 26.9, use both installed (android-app.md "Not done"). Emulator only showed 26.9 backup into ours.
- device Wear: Real watch + phone with released 26.9: add beside released watch app, unlock, decoy, code, remove. Shown: moves 24/24 over pipes, two emulators over virtual Bluetooth.
- run Windows: beside 26.9 on real Windows x64: backup and device, out and back, 26/26. Not tried: 26.6-26.8, two PCs, a public relay, arm64. (`reports/windows/moves.md` f83249f9)
- 🔴 Linux: moves 27/27; beside released 24 of 25 (4443): X11 window class, no dock icon; mend on vulti/x11-window-class. Not run: one browser, one share, Wayland. (`reports/production/linux.md` at `vulti-wip/linux-files` bf453077)
- device Safari ext.: Mac with released Vulti and its Safari extension beside ours: each fills for its own app; vault moves do not apply to the extension (`reports/ext/try-it.md` 66a24c88)
- 🟢 Chrome ext., Edge ext., Firefox ext.: side by side with released 18/18, 18/18, 17/17 (app answers made up); vault moves are the app's. (`reports/ext/bar.md` e36f1cbd)
- nobody Wasm app: Judged on vulti-wip/wasm-rows 5516136c3 (not on main): 26.6-26.9 into the browser 8 of 8, out refused as decided. (`reports/production/TEST-NOW.md` f2adc540)

### I: Upgrade in place of the released app, its store read where it lies (decision 74)

- device Mac: device, owner present: it touches the released app on the owner's Mac (side by side; its folder read in place). Linux part shown.
- device iPhone: Own build over own build kept the vault (4422). Over released app needs its ids and signing (owner:); meanwhile U4 in simulator: released Swift app files.
- run Apple Watch: Run watch-apple.md entry W step 5: Rust watch app, Blood over it, back, in simulator. On a watch needs released id and team (owner:).
- 🔴 Android: Released store take-over, AutoFill choice and slot key written on vulti-wip branches, update being tried on emulators; not on main. x86-64 missing. (`reports/production/as-update.md` 77ff60df)
- 🔴 Wear: Released watch ships armeabi-v7a; no pinned-compiler 32-bit build. 64-bit upgrade and back 16/16 on emulators. Targets/Wear session. owner: app id, key. (`reports/wear/release.md` c8e89e82)
- 🔴 Windows: Store take-over missing; not owed now: decision 77 puts upgrade in place last. (`reports/production/windows.md` a11b4943)
- 🔴 Linux: Released store opens 43/43 only by code no build calls; package/folder names are constants (as-update.md). Linux session. (`reports/upgrade/report.md` 5772deb9)
- device Safari ext.: Mac: released 26.9 app updated in place (REPLACES_RELEASED=yes), its Safari extension still on and filling. No run (`reports/ext/try-it.md` 66a24c88)
- 🟢 Chrome ext., Edge ext., Firefox ext.: store update from released 26.9: 12/12 in each; through the browser's updater in Chromium and Edge. Stores: owner. (`reports/ext/bar.md` e36f1cbd)
- nobody Wasm app: Judged on vulti-wip/wasm-rows 5516136c3 (not on main): does not apply.

### S: Secrets, Lock, decoy, no dumps

- run Mac: Mac queue 178. Dumps mended in source (561e2d6cd, de5b19829), Delete-vault copy 484cc674: neither run on a Mac; stacks not searched. Run the list in reports/crash/apple-mend.md. (`reports/crash/apple-mend.md` de5b1982)
- 🔴 iPhone: .ListClear and export protection built on vulti-wip/phone-list, not on main or a phone; exports still clear while unlocked; our files set no protection class (released sets one). (`reports/review-2026-12-30/secure.md` 4d36532d)
- run Apple Watch: log and stored 0 secrets; memory no more than the Rust but not 0 (Swift around the core); watch/leaks-sim.sh not run. (`reports/production/watch-apple.md` 06f05b19)
- 🔴 Android: Clipboard mended and read by secure, red until the toolkit pin lands; picture wipe (callers.patch) waits for the same pin. (`reports/production/TEST-NOW.md` cff098ac)
- run Wear: rerun on 4448: 127 places, 0 found, emulator only; report on vulti-wip/wear-kept 173f7cdee, not on main, counted when it lands.
- run Windows: picture wipe mended, card reader 0 left on x64/arm64 (run 53039163490). Not run on Windows: clipboard after paste; dumps and decoy not re-reported. (`reports/windows/moves.md` f83249f9)
- 🔴 Linux: A press, on Lock too, can be lost on a busy computer. Picture callers.patch unapplied (waits for the toolkit pin). (`reports/production/TEST-NOW.md` fab57b1c)
- nobody Safari ext.: No search of Safari extension storage, logs or socket traffic for secrets on current code; no check. Secure session
- as released Chrome ext., Edge ext., Firefox ext.: storage, profile files, consoles, memory as released; clipboard line is the released code, not looked at. (`reports/ext/bar.md` e36f1cbd)
- 🔴 Wasm app: Judged on vulti-wip/wasm-rows 5516136c3 (not on main): experiment as the honest end. (`reports/web/demo.md` 96b04d94)

### T: No stand-in or test door

- run Mac: Mac queue 178 (Mac offline since 31 Dec 20:35). release/gate.sh IR 0 of 46 (release/green, Linux). No built Mac app of current main swept: check.py and switches.py on a Mac; release/build.sh mac not on main.
- run iPhone: iOS queue 67 (Mac offline since 31 Dec 20:35). Script reads now behind VB_DRIVE (simulator). No built iPhone app of main swept: release/check.py on the device .app; no release/build.sh ios yet.
- run Apple Watch: check written (26 of 26 broken refused); no real VultiWatch.app swept until W5a. (`reports/production/watch-apple.md` 9dd6ddeb)
- 🟢 Android: release/build.sh android, main 2375bfc6 (4443): the check finds nothing in the release APK (`reports/production/TEST-NOW.md` b92114d2)
- 🟢 Wear: 4448, main 9f0e2cdb: release check 0 of 53; the 32-bit file is test-only. (`reports/production/TEST-NOW.md` eee5a348)
- 🟢 Windows: Release build x64 and arm64 on 0.0.27; identity sealed by DPAPI. Plain-file red mended. TEST packages keep stand-in keys by design. (`reports/production/windows.md` 4d0684da)
- 🟢 Linux: x86-64 release build 0 of 52, 0 faults, switches write 0 bytes. arm64 package of 4438: TEST-NOW says check 0. (`reports/production/release.md` 12ad6824)
- device Safari ext.: Mac: release/build.sh mac then release/check.py over the .appex; no Apple release build has ever run (`reports/ext/try-it.md` 66a24c88)
- 🟢 Chrome ext., Edge ext., Firefox ext.: Release check 0 of 52 on the 4438 zips (main 7c86390a); no blood/ext change since (`reports/production/TEST-NOW.md` 01c40996)
- 🔴 Wasm app: Judged on vulti-wip/wasm-rows 5516136c3 (not on main): experiment as the honest end. (`reports/web/demo.md` ec1ae1f6)

### C: Core = Rust, building compiler

- run Mac: Mac queue 178 (Mac offline since 31 Dec 20:35). Core 0 wrong on Linux x86-64/arm64 by the pin; nothing run on an Apple system on 0.0.27. Mac agent: mac/differential/run.sh on the Mac.
- run iPhone: iOS queue 67 (Mac offline since 31 Dec 20:35). Nothing of the core run on an Apple system on 0.0.27. iOS agent: the 24 parts in the iOS simulator (fork ios-core.md on vulti/targets).
- run Apple Watch: arm64_32 all 24 parts 1,780,458 cases 0 wrong, emulated (826127a6); arm64 0.0.27 on Linux. Owed: on watchOS simulator (ios-core.md), iOS agent.
- 🟢 Android: android-arm64 library on 0.0.27, main 8e79fa732: 3,560,884 cases, 0 wrong, 0 traps, 6/6 broken copies caught; qemu, threads left out. (`reports/production/android-app.md` c92937fd)
- 🔴 Wear: 32-bit core is not on the pinned compiler. arm64: 503,836 cases 0 wrong. Targets session: land armv7 in the pin. (`reports/production/TEST-NOW.md` eee5a348)
- 🟢 Windows: Real Windows x64 and arm64, pin 565f42c7. (`reports/production/windows.md` 1a336828)
- 🟢 Linux: Pin 565f42c7: 7.1M cases x86-64 and arm64, 0 wrong; slow gate core 348/0 and 24 harnesses 285/0. (`reports/fork/move-0.0.27/core.md` 566b3583)
- nobody Safari ext.: does not apply: Blood part is a socket relay with no core crypto; no report says so (`reports/ext/report.md` 8820301d)
- 🟢 Chrome ext., Edge ext., Firefox ext.: does not apply: the extension zips hold no Blood code, so no core (`reports/production/TEST-NOW.md` 429d47ec)
- 🔴 Wasm app: 3,560,884 cases, 2 wrong (hidden_picture_hide): the host's powf in Node; 0 wrong with glibc's. A browser uses its own powf. (`reports/fork/move-0.0.27/core.md` 2d6bf420)

### P: Speed and size

- run Mac: last timed on 0.0.23 (newLogin 1.23, hide 1.1); mends since on main. Mac queue: mac/differential/speed.sh and the app beside released. (`reports/fork/move-0.0.27/core.md` 7bf151da)
- run iPhone: iOS agent: ios/ui_shell/time.sh on vulti-wip/speed-rows 0342bd637; a phone needs a trial app id (owner:). (`reports/speed-of-work/iphone.md` e3c400a5)
- run Apple Watch: 0 of 16 calls over the Rust on Linux, 0.0.27; no Mac or watch run (Mac queue). (`reports/production/watch-apple.md` 06f05b19)
- device Android: arm64 phone: cold start, unlock, 1,000 logins, frames, beside released (android-app.md step 9). No Android speed table exists; emulator shows none.
- 🔴 Wear: 32-bit calls meet the Rust only on a commit that is not the pin; arm64 meets (packSummary first call accepted). No watch time. (`reports/production/TEST-NOW.md` eee5a348)
- run Windows: table timed (run 53091129501): newLogin 0.94; above 1.00: view "mail" 1.35 (x64), VaultLog.fromBytes 1.36 (arm64). Table not yet in a file. (`reports/windows/rough.md` 26ee2e72)
- run Linux: newLogin mended, totpFromSecret 1.16 closed by the coordinator; app beats released. Owed: the whole 89-row table timed again on main. (`reports/fork/move-0.0.27/core.md` 7bf151da)
- nobody Safari ext.: No Safari timing or appex size beside released extension on current code; on a Mac. Speed-of-work + Mac agent
- 🔴 Chrome ext., Edge ext., Firefox ext.: speed: no difference beside released 26.9 on Linux (40 rounds; two rows not run in Firefox); red by size only, if the zip counts (`reports/speed-of-work/extension-and-web.md` eee07f95)
- 🔴 Wasm app: Judged on vulti-wip/wasm-rows 5516136c3 (not on main): 3.3 s stand-still, being mended. (`reports/speed-of-work/extension-and-web.md` eee07f95)

### L: Look as the Mac app

- run Mac: Thin words: ui-text is in pinned toolkit 7877893d (move-0.0.27/toolkit.md), never pictured. Mac agent: render.md 5k/5l and pictures beside Swift app on 4439.
- device iPhone: the simulator is enough: first page, list, a login, Settings beside the Mac's (`reports/ui/ledger-ui.md` 31219f58)
- 🟢 Apple Watch, Wear: the released app's screens; nothing of ours is drawn (for the coordinator: or "does not apply") (`reports/ui/ledger-ui.md` 31219f58)
- run Android, Wasm app: four pages beside the Mac's: emulator; Chromium (`reports/ui/ledger-ui.md` 31219f58)
- run Windows: home, list, login, settings by eye beside Mac Blood pictures agree; not dark, other scales, languages. (`reports/windows/rough.md` d49b04da)
- device Linux: what is handed over to be drawn is the Mac's in 562 (Linux) and 608 (Windows) of 744 views, the rest are the system's own rows and words; a picture of four pages beside the Mac's is owed (`reports/ui/ledger-ui.md` 31219f58)
- 🟢 Safari ext., Chrome ext., Edge ext., Firefox ext.: the released popup in the app's colours; the colours checked against the app's (`reports/ui/ledger-ui.md` 31219f58)

### M: Massive testing

- run Mac: Mac queue 178 (Mac offline since 31 Dec 20:35). Gate, walks, fuzz are Linux (slow gate whole on 666d275e). Mac agent: 2-3 real devices, checks/net/two, large-vault.sh; full disk/kill on a Mac has no script.
- run iPhone: iOS queue 67 (Mac offline since 31 Dec 20:35). blood test app --release 68/68 on 30 Dec (branch, 0.0.25); Linux gate covers entry. Run on current main; 2-3 devices, bad network, kill on the iPhone.
- run Apple Watch: 600 kills and link faults on each core, 0 wrong on Linux; entry W steps 3-4 not run. (`reports/production/watch-apple.md` 06f05b19)
- nobody Android: Shown: 61 scripts on the emulator, two-device walk. No full disk, killed mid-save or bad-network check of the Android shell. Android session.
- run Wear: 0 wrong in programs and two emulators; not run: a whole disk full, power loss, a real watch. (`reports/production/watch-wear.md` 3635e180)
- run Windows: 4450: walk 520/520, kill at every save step 192/192, bad network 12/12, fuzz clean. Missing: two PCs, full disk not named, sleep/network change. (`reports/windows/rough.md` 26ee2e72)
- 🔴 Linux: Bad network red on 4443 (our fault), mended on vulti-wip/fetch-no-panel (36/36); full disk 23/23 on vulti-wip/not-saved. Slow gate, kill, fuzz replay green. Green when both land. (`reports/production/linux.md` at `vulti-wip/linux-files` 508449c5)
- device Safari ext.: Mac: the site walk has no Safari driver; by hand including app quit (ext/mac.md step 12). No walk, fuzz or kill run in Safari (`reports/ext/try-it.md` 66a24c88)
- 🟢 Chrome ext., Edge ext., Firefox ext.: app faults, no network, full disk, odd answers (1,000/250/100 rounds): 0 errors, as released. (`reports/ext/bar.md` e36f1cbd)
- nobody Wasm app: Judged on vulti-wip/wasm-rows 5516136c3 (not on main): 28 checks, 66 kills, 0 lost. (`reports/web/demo.md` 3d01f8f9)

### H: Real hardware

- device Mac: Owner's Mac runs 4427 (0.0.27), owner earlier "all works"; no counts. Install 4439, do TEST-NOW "Mac, Check first" and write each result. (`reports/production/TEST-NOW.md` 1eeb0c9d)
- device iPhone: iPhone Air runs 4427 (0.0.27); only "unlocked" reported. Install 4439, do TEST-NOW "iPhone, Check first" (10 points) and write results. (`reports/production/TEST-NOW.md` 1eeb0c9d)
- device Apple Watch: No physical watch seen by the Mac. Pair the owner's watch (Developer Mode), run TEST-NOW W5, W6 and its 10 checks. owner: yes to registering. (`reports/production/TEST-NOW.md` 24644ee2)
- device Android: arm64 phone: android-app.md steps 1-10 with a test vault; the 4439 arm64 files have been started by nobody.
- device Wear: Real Wear OS watch: reports/wear/watch-entry.md and TEST-NOW Wear steps; nobody has run it on one.
- device Windows: Windows 11 PC with TPM and Hello: release build makes a vault, camera, Wi-Fi, graphics card, SmartScreen (needs-windows.md).
- device Linux: A real Linux PC with GNOME/KDE, graphics driver, camera, polkit, keyring; arm64 machine; a Fedora. (Decision 60 makes cloud machines the target: owner may waive.)
- device Safari ext.: Owner's Mac (and macOS Safari profile without released extension): ext/mac.md steps 8-13 (`reports/ext/try-it.md` 66a24c88)
- device Chrome ext.: Load 4438+ zip in real Chrome/Brave on the owner's Mac or a PC; Get, Save, code, lock. Only Brave run (30 Dec, pre-0.0.27, chrome-try.md)
- device Edge ext.: A person loads the zip in Edge on a real Windows PC (or Mac) with the app of same build; Get, Save, code, lock
- device Firefox ext.: A person loads the add-on in Firefox on a real computer with the app of same build; Get, Save, code, lock
- device Wasm app: A person opens app.html on a real computer, a phone, and Safari; make vault, reload, unlock, backup and restore (`reports/production/TEST-NOW.md` f2adc540)

### R: Store rules

- device Mac: notices in the bundle and shown (6abd29316), no manifest asked; built by no Mac (Mac queue); VoiceOver unheard (`reports/production/notices.md` 8abf2465)
- device iPhone: notices and privacy manifest made by the build (6abd29316), compared on Linux only; Mac agent: test-now/iphone.sh; VoiceOver (`reports/production/notices.md` 8abf2465)
- device Apple Watch: notices carried (6abd29316), shown nowhere as released; built by no Mac; a reader once on a watch (`reports/production/notices.md` 4597efb7)
- device Android, Windows: the reds of 30 December are mended (notices in every package, the Wayland protocols named, Android's reader tree); a screen reader once on each (`reports/ui/ledger-ui.md` 73508b8a)
- device Wear: Wear: notices are in the package; a reader once. Watch: whether its package carries the notices was not looked at (`reports/ui/ledger-ui.md` 73508b8a)
- device Linux: a11y.py 40/40 on the pin (toolkit adapter, not a package); notices in packages; Orca not heard: a desktop with Orca (`reports/production/linux.md` at `vulti-wip/linux-files` ef3f8e15)
- device Safari ext., Chrome ext., Edge ext., Firefox ext.: the owner, at the upload: confirm the data form; the reasons exist; popup: 43 controls, all named (`reports/ui/ledger-ui.md` 73508b8a)
- run Wasm app: Judged on vulti-wip/wasm-rows 5516136c3 (not on main): check.py 0 found; a reader on a device. (`reports/production/notices.md` 8abf2465)

### D: Docs, clean build

- run Mac: Mac queue 178 (Mac offline since 31 Dec 20:35). README/compiler reds mended (31140ce9 scripts/check.sh, 13a8dcf8; Linux only). No app build from a clean Mac: scripts/test-now/mac.sh on a fresh machine or user.
- run iPhone: iOS queue 67 (Mac offline since 31 Dec 20:35). README/compiler reds mended for libraries (31140ce9, 13a8dcf8). scripts/test-now/iphone.sh has not run to its end on a Mac: iOS agent, clean checkout.
- run Apple Watch: TEST-NOW W0-W4 ran on the Mac (W2 part failed, script mended since). Run W0-W5a whole from a clean checkout: iOS agent.
- run Android: Follow release/README on a fresh machine for android; README-fails and three-compilers reds (30 Dec) mended (87117aba one-compiler) but no clean-machine run since.
- 🟢 Wear: followed from the docs on a bare Ubuntu 24.04 (chroot): same bytes, after four mends. (`reports/production/watch-wear.md` 3635e180)
- 🟢 Windows: release/README lines in a bare Ubuntu container: EXE and MSI, x64 and arm64, check 0 (main 390129634, run 53107391392, as the Windows session reports; page names run 53078946748; unsigned, not installed). (`reports/windows/rough.md` d49b04da)
- run Linux: Follow release/README on a fresh machine; same bytes on two set-up machines shown. Symbol-font and pin reds mended (87117aba).
- device Safari ext.: Mac: follow ext/mac.md Build from a clean checkout; its steps still name 3f6bfc16 clone and were not run whole (`reports/ext/try-it.md` 66a24c88)
- 🟢 Chrome ext., Edge ext., Firefox ext.: documented commands in an empty home from a new clone of 2375bfc6: the release session's own bytes (same machine). (`reports/ext/bar.md` e36f1cbd)
- run Wasm app: Judged on vulti-wip/wasm-rows 5516136c3 (not on main): from nothing in 8 minutes.

### E: Owner's steps: release build, signing, store files (shown, not counted)

- 🔴 Mac: release/build.sh on main has no mac; rehearsal is on vulti-wip/release-apple, 4 of 37 files differed. Release session + Mac agent land it. owner: signing. (`reports/production/release.md` 404d2956)
- 🔴 iPhone: No ios in release/build.sh on main; no release build of the iPhone app ever. Release session + iOS agent. owner: profiles, signing. (`reports/production/release.md` 404d2956)
- 🔴 Apple Watch: No release build for the watch; only hand steps W0-W6. Release + watch sessions. owner: signing. (`reports/production/try-it.md` 2e9b0ace)
- 🟢 Android: 4443: APK and bundle byte for byte from two clones, empty caches; one machine. owner: signing. (`reports/production/android-app.md` e68866f5)
- 🟢 Wear: one command, same bytes on two systems; steps in release-steps.md. owner: id, key, signing. (`reports/production/watch-wear.md` 3635e180)
- 🟢 Windows: One command, EXE and MSI same bytes on two machines (3733c8613), pins in release/pins, steps in release-steps.md W. owner: signing. (`reports/production/windows.md` 4d0684da)
- 🟢 Linux: x64 one command, same bytes, check 0, release/pins, release-steps.md L. arm64 built once, not compared. owner: package signing. (`reports/production/release.md` 12ad6824)
- device Safari ext.: Mac: release/build.sh mac twice with the appex; not shown (release.md). owner: signing, notarizing (`reports/ext/try-it.md` 66a24c88)
- 🟢 Chrome ext., Edge ext., Firefox ext.: One command, same bytes, check clean; steps in release-steps.md B. owner: store ids, Mozilla signing, upload (`reports/production/TEST-NOW.md` 01c40996)
- run Wasm app: Judged on vulti-wip/wasm-rows 5516136c3 (not on main): two clones, one archive. (`reports/web/demo.md` 8676ccd1)

### V: Re-proved on Blood 0.0.27

- run Mac: Mac queue 178 (Mac offline since 31 Dec 20:35). All 45 harnesses passed on x86-64 (24bde638e; 3 pictures on a branch). The Mac library on an Apple system owed: mac/differential/run.sh.
- run iPhone: iOS queue 67 (Mac offline since 31 Dec 20:35). All 45 harnesses passed on x86-64 (24bde638e; 3 on a branch); nothing on iOS by 0.0.27. iOS agent: core parts in simulator (ios-core.md); session: all 45.
- run Apple Watch: Linux/emulation on 0.0.27: cases, engine 1,098 checks, 36/36 broken (watch.md). Not on watchOS: simulator run; watch/speed.sh.
- 🟢 Android: core re-proved on 0.0.27 for android-arm64 (qemu); app scripts on the pin 61/61 (4443). No phone. (`reports/production/android-app.md` c92937fd)
- 🟢 Wear: arm64: 504,564 cases 0 wrong, engine 132/132 on 0.0.27; 32-bit not on the pin. (`reports/production/watch-wear.md` 3635e180)
- 🟢 Windows: Whole Windows table on 565f42c7/toolkit 7877893d: installs 55/55, scripts 520, keys 27/42. (`reports/production/windows.md` 1a336828)
- 🟢 Linux: Core on the pin both arches; app suite 920/920 and linux checks on 565f42c7 (production/linux.md). (`reports/fork/move-0.0.27/core.md` 566b3583)
- 🟢 Safari ext.: Blood part on 565f42c7 3/3 and 9/9 (Linux); appex built and signed on the Mac with it (c890c5644). (`reports/ext/bar.md` e36f1cbd)
- 🟢 Chrome ext., Edge ext., Firefox ext.: does not apply: no Blood code in the zips (4438 walk was against the 0.0.27 app) (`reports/production/TEST-NOW.md` 429d47ec)
- 🟢 Wasm app: re-proved on the pin for wasm32: 24 parts x 2 seeds, 9/9 broken copies caught; the 2 wrong are the host's powf. (`reports/fork/move-0.0.27/core.md` 2d6bf420)

### K: Stack searched with a stack of its own

- nobody Mac, iPhone, Apple Watch, Android, Wear, Windows, Linux, Safari ext., Chrome ext., Edge ext., Firefox ext., Wasm app: not judged
