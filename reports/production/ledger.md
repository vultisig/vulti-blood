# Towards production: the bar, platform by item

Built by `checks/ledger/production.py` from main 00878a15 (2026-12-31T16:02:28+00:00); do not edit. The bar is point 4 of `BRIEF.md`, plus the release-build (E) and 0.0.27 (V) columns. Nothing here says ready, secure, verified or equivalent.

🟢 a report shows the whole item ran there, with counts. 🔴 a report shows it failing or missing. ❔ nobody has shown it. A red from the reviews of 30 December was seen at `c513f7a1`; main has moved since and nobody has reviewed or rerun it.

**5 green, 54 red, 123 unknown.**

## Where we stand on the six steps (decision 77)

| Step | Cells | 🟢 | 🔴 | ❔ |
|---|---|--:|--:|--:|
| 1. Main green | gate | met at `658cd59e`; 983 commits outside reports and checks since | | |
| 2. Pins to Blood 0.0.27 (compiler suite, core re-proof) | C, V | 0 | 0 | 24 |
| 3. Upgrade and mixed-fleet runs committed | U, I | 0 | 1 | 23 |
| 4. Release check green per platform | E, T | 4 | 3 | 17 |
| 5. Separate apps first | F, U, S, T, C, P, L, M, H, R, D, E, V | 5 | 53 | 98 |
| 6. Upgrade in place | I, H | 0 | 6 | 18 |

**Current step: 2. Pins to Blood 0.0.27 (compiler suite, core re-proof)** (the first whose cells are not all green).

**The three largest blockers of step 2 (pins to 0.0.27):**

1. A secret left in memory on 0.0.27 (the secure session) blocks the pin until `vulti-wip/review-secure` `1d34da54c` is on main.
2. The quick rebuild leaves residue on 0.0.27; its mend `129b83872` is not verified on the pin.
3. The core re-proof on 0.0.27 is part: 42 of 45 harnesses, arm64 of the newest commit unfinished.

Reported 30 December and not on any page read here: the upgrade session ran the slow gate part green on main `1a70d7dc`.

| Platform | F | U | I | S | T | C | P | L | M | H | R | D | E | V | Rows built / fully evidenced |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| Mac | 🔴 | ❔ | ❔ | 🔴 heap | ❔ | ❔ | 🔴 | 🔴 | ❔ | ❔ | 🔴 | 🔴 | ❔ | ❔ | 205 / 0 of 219 |
| iPhone | 🔴 | ❔ | ❔ | 🔴 heap | 🔴 | ❔ | ❔ | ❔ | ❔ | 🔴 | 🔴 | 🔴 | ❔ | ❔ | 6 / 0 of 201 |
| Apple Watch | ❔ | ❔ | ❔ | ❔ heap | ❔ | ❔ | 🔴 | ❔ | ❔ | 🔴 | 🔴 | 🔴 | ❔ | ❔ | 0 / 0 of 10 |
| Android | 🔴 | ❔ | ❔ | 🔴 heap | 🔴 | ❔ | ❔ | ❔ | ❔ | 🔴 | 🔴 | 🔴 | ❔ | ❔ | 7 / 0 of 196 |
| Wear | ❔ | ❔ | ❔ | ❔ heap | ❔ | ❔ | 🟢 | ❔ | ❔ | 🔴 | 🔴 | 🔴 | ❔ | ❔ | 0 / 0 of 10 |
| Windows | 🔴 | ❔ | ❔ | 🔴 heap | 🔴 | ❔ | 🔴 | ❔ | 🔴 | 🔴 | 🔴 | 🔴 | ❔ | ❔ | 2 / 0 of 204 |
| Linux | 🔴 | 🔴 | ❔ | 🔴 heap | 🟢 | ❔ | 🔴 | ❔ | 🔴 | 🔴 | 🔴 | 🔴 | ❔ | ❔ | 10 / 0 of 203 |
| Safari ext. | 🔴 | ❔ | ❔ | ❔ heap | ❔ | ❔ | ❔ | ❔ | ❔ | ❔ | ❔ | 🔴 | ❔ | ❔ | 0 / 0 of 30 |
| Chrome ext. | 🔴 | ❔ | ❔ | ❔ heap | 🟢 | ❔ | ❔ | ❔ | ❔ | ❔ | ❔ | 🔴 | ❔ | ❔ | 7 / 0 of 29 |
| Edge ext. | 🔴 | ❔ | ❔ | ❔ heap | 🟢 | ❔ | ❔ | ❔ | ❔ | ❔ | ❔ | 🔴 | ❔ | ❔ |  |
| Firefox ext. | 🔴 | ❔ | ❔ | ❔ heap | 🟢 | ❔ | ❔ | ❔ | ❔ | ❔ | ❔ | 🔴 | ❔ | ❔ |  |
| Wasm app | 🔴 | ❔ | ❔ | 🔴 heap | ❔ | ❔ | ❔ | ❔ | ❔ | ❔ | 🔴 | 🔴 | ❔ | ❔ | 157 / 0 of 221 |
| Extensions in Blood (Chrome, Safari) | ❔ | ❔ | ❔ | ❔ heap | ❔ | ❔ | ❔ | ❔ | ❔ | ❔ | ❔ | 🔴 | ❔ | ❔ |  |

Columns: **F** features of the releases to 26.9; **U** moves across and back, mixed devices sync, side by side nothing fights (decision 73; ships first); **I** upgrade in place of the released app, its store read where it lies (decision 74); **S** secrets, lock, decoy, no dumps; **T** no stand-in or test door; **C** core = rust, building compiler; **P** speed and size; **L** look as the mac app; **M** massive testing; **H** real hardware; **R** store rules; **D** docs, clean build; **E** release build: one command, reproducible, no test door, one file of versions, owner's steps written; **V** re-proved on blood 0.0.27. **S** marked *heap*: the stack has not been searched with a stack of its own.

## The ten cells that block most, ranked

By what a person could lose or leak first, then by what keeps a platform from shipping at all.

| # | Cell | Why it blocks | What turns it green |
|---|---|---|---|
| 1 | Moves across and back (🔴 Linux, ❔ the rest) | Backup and Add device work both ways on Linux, but main fails on large vaults and files over the link; no other platform run; side by side never run | `vulti-wip/review-upgrade` on main; the same runs per platform; side by side on one device |
| 2 | Secrets: every app (🔴/❔, heap only) | Delete vault leaves a copy, pictures and exports unwiped or in the clear; the decoy mend is on main but not re-reviewed; no stack search | Each platform's finding mended; `onlooker.py` rerun on current main; stacks searched |
| 3 | Massive testing: the five shared-screen apps (❔/🔴) | 150 files landed after the last green gate (eb9bd2f7) | `push.sh` and `slow.sh` green on current main, and reported |
| 4 | Core = Rust, all platforms (❔) | No run of the differential on the compiler that builds the apps | The 25 parts, `residue.sh`, `threads.sh` on 0.0.27, 0 wrong (column V too) |
| 5 | No stand-in: iPhone (🔴), with its Features | The device build is text edits over a software-key app | The device app as source on main, with tests of its key path |
| 6 | Secrets: Delete vault, Mac and iPhone (🔴) | A deleted vault stays on disk | The originals removed; a test that looks in both places |
| 7 | No stand-in: Android, Linux, Windows (🔴) | The network identity is a plain file | Each platform's key store |
| 8 | Real hardware: iPhone (🔴), Mac (❔) | Nothing of the newest toolkit or compiler has run on either | The review's Mac list, counts written down |
| 9 | Features: Android, Linux, Windows, extensions (🔴) | Most rows are only part, or owed | `reports/ledger.md` rows to yes |
| 10 | Store rules: every app (🔴) | No privacy manifest (Mac, iPhone), no licence notices, Android unreadable by screen reader, iPhone names a private function | `vulti-wip/review-store` in; manifests tracked; packages carry and show the notices |

## Rows outside the platform table



| Row | State | What it rests on |

|---|---|---|

| Proofs are of the present sources | ❔ | The verification session: 96 of 96 at main `9be290b0` with `vulti-wip/review-verification` `1e3bd96e` (95 by one full regeneration, 110 minutes, the decoy-guards one apart). Green only once `1e3bd96e` is on main. |
| Pasted password leaves nothing | 🟢 wasm page, Linux; ❔ elsewhere | The secure session, `daa60c3b9`: page 6 of 15 before, 0 of 150 after a paste (published page of 31 December, 08:04 UTC); Linux freed blocks over 140 pastes 1 place before, 0 after; 600 of 600 after Lock clean; test red before, both broken copies caught. Not run: iPhone, Mac, Windows, arm64, a real phone. Android: emulator only, on an earlier build. |
| The core compared with the real Rust on the pinned compiler (565f42c7b, Blood 0.0.27) | ❔ part, 42 of 45 harnesses | `reports/fork/move-0.0.27/core.md` section 2 (`65bf5923`). Library whole, x86-64: 7,121,768 cases, 0 wrong, main `0cd6dad7`; arm64 of that commit not finished. Per the session on 31 December, 42 of 45 on main (the page still says 23); the three picture ones pass on `vulti-wip/picture-speed` only, and picture_gallery fails on main until its mend lands. |



What the decoy-guards proof does **not** show (`verification/cic/isolation/README.md`): isolation of the decoy from the real vault. It is a model; from the shipped source only the first statement of seven functions is read. Nothing about indistinguishability, other writes or reads, or information flow.

## What each cell rests on

### F: Features of the releases to 26.9

- 🔴 Mac, iPhone, Android, Windows, Linux: new messages no release has; nothing new is switched on without the coordinator (`reports/review-2026-12-30/ui-app.md` d1963867)
- 🔴 Mac: behaviour of v26.9 owed (rows 82, 86, 87) (`reports/ui/screens-b.md` c0194985)
- 🔴 Mac, iPhone, Android, Windows, Linux: iroh off in every app (decision 66); iroh session 30 Dec: relay 138/138 on Linux at c1138587 on vulti-wip/review-net, direct paths not begun, unreviewed (`reports/review-2026-12-30/net.md` 6a1aaa6f)
- 🔴 iPhone: the device app is made by text edits; it is not source on main (`reports/review-2026-12-30/apple-docs.md` 07f56fdb)
- ❔ Apple Watch: the new watch views are fixtures; the core watch is earlier work, unproven on a device (`reports/review-2026-12-30/apple-docs.md` 07f56fdb)
- ❔ Apple Watch: 26.9 engine on Blood: 645 checks 0 wrong on Linux; released SwiftUI; 26.9 never built on a Mac (`reports/production/watch-apple.md` 92012a79)
- 🔴 Android: most rows only part (reports/ledger.md) (`reports/android/ui-plan.md` f60491f4)
- ❔ Wear: core calls run; the features row by row are part (reports/ledger.md) (`reports/wear/linux.md` 07df62ec)
- ❔ Wear: released 26.9 program untouched on the Blood core, own screens; never used by hand on a watch (`reports/production/watch-wear.md` b4992378)
- 🔴 Windows: rows owed; see reports/ledger.md (`reports/windows/needs-windows.md` d663e17b)
- 🔴 Linux: owed: TPM keys, identity in the keyring, photos of codes, camera, PDF, browser registration (`reports/linux/plan.md` ffa1acf8)
- 🔴 Safari ext., Chrome ext., Edge ext., Firefox ext.: extension rows are part, none fully evidenced (reports/ledger.md) (`reports/ext/report.md` 8820301d)
- 🔴 Wasm app: 110 work, 48 unwalked, 63 stand-in or missing of 221 (`reports/web/demo.md` dc780b5b)
- ❔ Extensions in Blood (Chrome, Safari): nobody has shown it

### U: Moves across and back, mixed devices sync, side by side nothing fights (decision 73; ships first)

- ❔ Mac, iPhone: the reviewer did not check that a released device still pairs (`reports/review-2026-12-30/ui-app.md` d1963867)
- ❔ Apple Watch: stored state only, on Linux (`reports/production/watch-apple.md` 92012a79)
- ❔ Wear: released engine as the phone with the Blood watch app over Bluetooth between two emulators: joined, vault, decoy, code; never between real devices (`reports/production/watch-wear.md` b4992378)
- 🔴 Linux: across and back 27 of 27 per release, 26.6 to 26.9; red on main: files over the unlock link, vaults above ~8,700 logins (mend on review-upgrade); side by side not run (`reports/upgrade/report.md` 5772deb9)
- ❔ Android, Windows, Safari ext., Chrome ext., Edge ext., Firefox ext., Wasm app, Extensions in Blood (Chrome, Safari): nobody has shown it

### I: Upgrade in place of the released app, its store read where it lies (decision 74)

- ❔ Mac, iPhone: part at most: released homes laid out on Linux, 148 of 148; no Swift file, keychain or device (`reports/upgrade/report.md` 5772deb9)
- ❔ Apple Watch: on a watch it needs the released app's id and team: the owner's (`reports/production/watch-apple.md` 92012a79)
- ❔ Wear: upgraded over the released app's library and back in an emulator, a watch that already helps a vault included (16/16, over the emulators' Bluetooth); the package's twin for emulators, a test app as the phone (`reports/production/watch-wear.md` 12828e8f)
- ❔ Windows: part: desktop store layout only, on Linux; DPAPI and installer not in it (`reports/upgrade/report.md` 5772deb9)
- ❔ Linux: part: released store opened in place and back, 43 of 43, by code no build calls; keyring not in it (`reports/upgrade/report.md` 5772deb9)
- ❔ Android, Safari ext., Chrome ext., Edge ext., Firefox ext., Wasm app, Extensions in Blood (Chrome, Safari): nobody has shown it

### S: Secrets, Lock, decoy, no dumps

- 🔴 Mac, iPhone: Delete vault leaves the older copy (by reading) (`reports/review-2026-12-30/secure.md` 4d36532d)
- ❔ Mac, iPhone, Android, Windows, Linux: decoy told from vault at c513f7a1 (disk and screen); mended in aca0f510, onlooker 0 of 7,811 per that commit; not re-reviewed (`reports/review-2026-12-30/secure.md` 4d36532d)
- 🔴 iPhone: exports lie in tmp in the clear while Files is open (`reports/review-2026-12-30/secure.md` 4d36532d)
- ❔ Apple Watch: core searches are the Mac library's; nothing looked for on a watch (`reports/production/watch-apple.md` 92012a79)
- 🔴 Android: not locked while a system picker is open (`reports/review-2026-12-30/secure.md` 4d36532d)
- ❔ Wear: core memory search finds nothing, constant-time look nothing unexplained, 0.0.27 arm64; Kotlin's copies as released (`reports/production/watch-wear.md` b4992378)
- 🔴 Windows: picture with the emergency key encoded without a wipe (`reports/review-2026-12-30/secure.md` 4d36532d)
- 🔴 Windows: picture encoders leave the picture in memory (`reports/review-2026-12-30/windows.md` 9c4ad59d)
- 🔴 Linux: a crash can write the open vault to disk (`reports/review-2026-12-30/secure.md` 4d36532d)
- 🔴 Wasm app: no wiping or constant time claimed in a browser (`reports/web/demo.md` 46d7097c)
- ❔ Safari ext., Chrome ext., Edge ext., Firefox ext., Extensions in Blood (Chrome, Safari): nobody has shown it

### T: No stand-in or test door

- ❔ Mac: a screenshot build is told by its name; no sweep of a shipped build for test doors (`reports/review-2026-12-30/secure.md` 4d36532d)
- ❔ Mac: release-kind IR on Linux: 0 of 38 needles (test kind 21); no built Mac bundle swept; lab names in TestGroup.h are outside the IR (`reports/production/release.md` bb28eeec)
- 🔴 iPhone: main builds with stand-in software keys; scripted mode in entry.blood (`reports/review-2026-12-30/apple-docs.md` 07f56fdb)
- 🔴 iPhone: device entry is source on vulti-wip/release, not compiled; main.m and TestGroup.h still hold lab names and a scripted read (`reports/production/release.md` bb28eeec)
- ❔ Apple Watch: none found by reading; radio stand-in in simulator builds only (`reports/production/watch-apple.md` 92012a79)
- 🔴 Android, Windows: network identity is a stand-in plain file (`reports/review-2026-12-30/secure.md` 4d36532d)
- ❔ Wear: library exports exactly the app's 701 names, checked at each build (`reports/production/watch-wear.md` 2f96708f)
- 🟢 Linux: x86-64 release build: 0 of 52 needles, 0 faults; app ends with 2 and writes nothing when asked by a runtime switch; same bytes on two machines; no arm64 release exists (`reports/production/release.md` 404d2956)
- 🟢 Chrome ext., Edge ext., Firefox ext.: store packages of main 666d275e: 0 of 52 needles, 0 faults, same bytes twice (`reports/production/release.md` 404d2956)
- ❔ Safari ext., Wasm app, Extensions in Blood (Chrome, Safari): nobody has shown it

### C: Core = Rust, building compiler

- ❔ Mac, iPhone, Apple Watch, Android, Windows, Linux, Wasm app: part: 42 of 45 harnesses on main (session, 31 Dec; page not yet updated); 3 picture ones pass on a branch only; library against the Rust 7,121,768 cases 0 wrong on x86-64 at 0cd6dad7; arm64 of that commit not finished (`reports/fork/move-0.0.27/core.md` 65bf5923)
- ❔ Apple Watch: 502,857 cases 0 wrong on 0.0.22; 0.0.27 owed (`reports/production/watch-apple.md` 92012a79)
- ❔ Wear: arm64: 503,836 cases 0 wrong; armeabi-v7a not built (`reports/production/watch-wear.md` b4992378)
- ❔ Safari ext., Chrome ext., Edge ext., Firefox ext., Extensions in Blood (Chrome, Safari): nobody has shown it

### P: Speed and size

- 🔴 Mac: two calls slower than the Rust (measured on Linux); draw 0.1 to 0.2 ms slower; app not beside the released one (`reports/review-2026-12-30/core.md` ed791296)
- 🔴 Apple Watch: two of 16 Swift-side calls slower than the Rust (constants, a once-in-a-life seed); the rest faster; Linux, no watch (`reports/production/watch-apple.md` 8faab6df)
- 🟢 Wear: 21 of 22 calls at or under the Rust, 0.467 over all (arm64, qemu, no watch); packSummary first call accepted by the coordinator; library 1.4 MB against 6.4 (`reports/production/watch-wear.md` 90af91c9)
- 🔴 Windows: 5 of 89 core calls slower than the Rust; app not timed on a PC (`reports/windows/speed.md` 4f75b6a5)
- ❔ Linux: against the released app nothing measured; packages 7.6 MB against 80.2 MB (`reports/linux/plan.md` ffa1acf8)
- 🔴 Linux: the locked start screen draws every frame: 16 s of CPU in 5 idle seconds on a software driver (`reports/review-2026-12-30/linux.md` a51bb258)
- ❔ iPhone, Android, Safari ext., Chrome ext., Edge ext., Firefox ext., Wasm app, Extensions in Blood (Chrome, Safari): nobody has shown it

### L: Look as the Mac app

- 🔴 Mac: pinned toolkit draws words thin; glass, pitch, resizing never pictured on a Mac (`reports/review-2026-12-30/toolkit.md` 1c5f29b3)
- ❔ iPhone, Apple Watch, Android, Wear, Windows, Linux, Safari ext., Chrome ext., Edge ext., Firefox ext., Wasm app, Extensions in Blood (Chrome, Safari): nobody has shown it

### M: Massive testing

- ❔ Mac, iPhone, Android, Windows, Linux: gate green on Linux at 658cd59e (787/787, slow 14/14); later commits and other platforms not covered; walks, fuzzing, bad networks not re-reported together (`reports/handoff/mac/QUEUE.md` cb0f1e86)
- ❔ iPhone: the iPhone workspace tests did not finish in 40 minutes (`reports/review-2026-12-30/apple-docs.md` 1ad837e4)
- 🔴 Windows: the pinned 0.0.25 toolkit falls at Lock on a real Windows; mend not taken (`reports/review-2026-12-30/windows.md` 9c4ad59d)
- 🔴 Linux: the toolkit's own Linux tests are red (`reports/review-2026-12-30/linux.md` a51bb258)
- ❔ Chrome ext.: 172 of 172 sites on Linux, at 3f6bfc16 on 0.0.23; not rerun on current main or compiler (`reports/ext/report.md` 8820301d)
- ❔ Apple Watch, Wear, Safari ext., Edge ext., Firefox ext., Wasm app, Extensions in Blood (Chrome, Safari): nobody has shown it

### H: Real hardware

- ❔ Mac: no Mac run of the pinned toolkit or of the two days of work (`reports/review-2026-12-30/toolkit.md` 1c5f29b3)
- 🔴 iPhone: never run on an iPhone (`reports/review-2026-12-30/apple-docs.md` 07f56fdb)
- ❔ Apple Watch: the new views were not run on a watch or simulator (`reports/review-2026-12-30/apple-docs.md` 07f56fdb)
- 🔴 Apple Watch: no real watch has run it (`reports/production/watch-apple.md` 92012a79)
- 🔴 Android: emulator only (`reports/android/ui-plan.md` df21b5e4)
- 🔴 Wear: Linux and an emulator only (`reports/wear/linux.md` 07df62ec)
- 🔴 Windows: TPM and Windows Hello need a real PC (`reports/decisions.md` 281766b9)
- 🔴 Linux: stand-ins for polkit, logind, portal, graphics card (`reports/linux/plan.md` ffa1acf8)
- ❔ Safari ext.: AutoFill and Safari have not run on a Mac (`reports/ext/report.md` 14fefa9b)
- ❔ Chrome ext., Edge ext., Firefox ext.: browsers on a Windows runner reached a test app, not the window; no Mac or Linux browser (`reports/windows/plan.md` 9d60dada)
- ❔ Wasm app, Extensions in Blood (Chrome, Safari): nobody has shown it

### R: Store rules

- 🔴 Mac: no privacy manifest; no licence notices; accessibility part (no VoiceOver heard) (`reports/production/store-rules.md` 85b7c870)
- 🔴 iPhone: names a private function; App Review refuses it (`reports/review-2026-12-30/fork.md` cb3addcd)
- 🔴 iPhone: no manifest, no notices, a permission text missing; no VoiceOver run (`reports/production/store-rules.md` 85b7c870)
- 🔴 Apple Watch: manifest and texts as released; no notices (`reports/production/store-rules.md` 85b7c870)
- 🔴 Android: accessibility fails (no reader tree on phone); no notices (`reports/production/store-rules.md` 85b7c870)
- 🔴 Wear: no notices (`reports/production/store-rules.md` 85b7c870)
- 🔴 Windows: no third-party notices; Narrator never tried (`reports/production/store-rules.md` 85b7c870)
- 🔴 Linux: notices do not name two Wayland protocols (`reports/review-2026-12-30/fork.md` cb3addcd)
- 🔴 Linux: notices part; no screen reader heard (AT-SPI 25/25 scripted) (`reports/production/store-rules.md` 85b7c870)
- ❔ Safari ext., Chrome ext., Edge ext., Firefox ext.: licences fine; data form and texts part; popup never tried with a reader (`reports/production/store-rules.md` 85b7c870)
- 🔴 Wasm app: licence file has one licence only (`reports/production/store-rules.md` 85b7c870)
- ❔ Extensions in Blood (Chrome, Safari): nobody has shown it

### D: Docs, clean build

- 🔴 Mac, iPhone, Apple Watch, Android, Wear, Windows, Linux, Safari ext., Chrome ext., Edge ext., Firefox ext., Wasm app, Extensions in Blood (Chrome, Safari): README build steps fail; compiler named three ways; no document says how to build 0.0.25 (`reports/review-2026-12-30/apple-docs.md` 07f56fdb)
- 🔴 Mac, iPhone, Apple Watch, Android, Wear, Windows, Linux, Safari ext., Chrome ext., Edge ext., Firefox ext., Wasm app, Extensions in Blood (Chrome, Safari): only release/ reads the pin file; ten toolkit pins and three compilers remain in platform scripts (`reports/production/release.md` bb28eeec)
- 🔴 Linux: no clean package from main at c513f7a1 (symbol font) (`reports/review-2026-12-30/linux.md` a51bb258)

### E: Release build: one command, reproducible, no test door, one file of versions, owner's steps written

- ❔ Mac, iPhone: scripts written, run on no Mac (`reports/production/release.md` bb28eeec)
- ❔ Wear: one command, same bytes twice (0.0.25); 0.0.27 packages installed and started in an emulator; id, name, key are the owner's; no THIRD-PARTY-NOTICES yet (`reports/wear/release.md` c8e89e82)
- ❔ Linux: same .deb and .rpm on two machines from one command; AppImage not on a second machine; arm64 refused (`reports/production/release.md` 566e2934)
- ❔ Chrome ext., Edge ext., Firefox ext.: one command, same bytes twice; a rehearsal on the branch; a store copy cannot yet reach the app (`reports/production/release.md` bb28eeec)
- ❔ Apple Watch, Android, Windows, Safari ext., Wasm app, Extensions in Blood (Chrome, Safari): nobody has shown it

### V: Re-proved on Blood 0.0.27

- ❔ Mac, iPhone, Apple Watch, Android, Windows, Linux, Wasm app: part: 42 of 45 harnesses on main (session, 31 Dec; page not yet updated); 3 picture ones pass on a branch only; library against the Rust 7,121,768 cases 0 wrong on x86-64 at 0cd6dad7; arm64 of that commit not finished (`reports/fork/move-0.0.27/core.md` 65bf5923)
- ❔ Apple Watch: 0.0.27 owed (`reports/production/watch-apple.md` 92012a79)
- ❔ Wear: core, engine tests, memory, constant time, the C layer's wipes, emulator upgrade all redone on 0.0.27, arm64 only; armeabi-v7a not built (`reports/production/watch-wear.md` b4992378)
- ❔ Safari ext., Chrome ext., Edge ext., Firefox ext., Extensions in Blood (Chrome, Safari): nobody has shown it

### K: Stack searched with a stack of its own

- ❔ Mac, iPhone, Apple Watch, Android, Wear, Windows, Linux, Safari ext., Chrome ext., Edge ext., Firefox ext., Wasm app, Extensions in Blood (Chrome, Safari): nobody has shown it
