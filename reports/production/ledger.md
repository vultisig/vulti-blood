# Towards production: the bar, platform by item

Built by `checks/ledger/production.py` from main 34712ee5 (2026-12-30T09:33:22+00:00); do not edit. The bar is point 4 of `BRIEF.md`, plus the release-build (E) and 0.0.27 (V) columns. Nothing here says ready, secure, verified or equivalent.

🟢 a report shows the whole item ran there, with counts. 🔴 a report shows it failing or missing. ❔ nobody has shown it. A red from the reviews of 30 December was seen at `c513f7a1`; main has moved since and nobody has reviewed or rerun it.

**0 green, 54 red, 114 unknown.**

| Platform | F | U | I | S | T | C | P | L | M | H | R | D | E | V | Rows built / fully evidenced |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| Mac | 🔴 | ❔ | ❔ | 🔴 | ❔ | ❔ | 🔴 | 🔴 | 🔴 | ❔ | 🔴 | 🔴 | ❔ | ❔ | 204 / 0 of 219 |
| iPhone | 🔴 | ❔ | ❔ | 🔴 | 🔴 | ❔ | ❔ | ❔ | 🔴 | 🔴 | 🔴 | 🔴 | ❔ | ❔ | 6 / 0 of 201 |
| Apple Watch | ❔ | ❔ | ❔ | ❔ | ❔ | ❔ | ❔ | ❔ | ❔ | ❔ | 🔴 | 🔴 | ❔ | ❔ | 0 / 0 of 10 |
| Android | 🔴 | ❔ | ❔ | 🔴 | 🔴 | ❔ | ❔ | ❔ | 🔴 | 🔴 | 🔴 | 🔴 | ❔ | ❔ | 7 / 0 of 196 |
| Wear | ❔ | ❔ | ❔ | ❔ | ❔ | ❔ | ❔ | ❔ | ❔ | 🔴 | 🔴 | 🔴 | ❔ | ❔ | 0 / 0 of 10 |
| Windows | 🔴 | ❔ | ❔ | 🔴 | 🔴 | ❔ | 🔴 | ❔ | 🔴 | 🔴 | 🔴 | 🔴 | ❔ | ❔ | 2 / 0 of 204 |
| Linux | 🔴 | ❔ | ❔ | 🔴 | 🔴 | ❔ | 🔴 | ❔ | 🔴 | 🔴 | 🔴 | 🔴 | ❔ | ❔ | 10 / 0 of 203 |
| Safari ext. | 🔴 | ❔ | ❔ | ❔ | ❔ | ❔ | ❔ | ❔ | ❔ | ❔ | ❔ | 🔴 | ❔ | ❔ | 0 / 0 of 30 |
| Chrome ext. | 🔴 | ❔ | ❔ | ❔ | ❔ | ❔ | ❔ | ❔ | ❔ | ❔ | ❔ | 🔴 | ❔ | ❔ | 5 / 0 of 29 |
| Edge ext. | 🔴 | ❔ | ❔ | ❔ | ❔ | ❔ | ❔ | ❔ | ❔ | ❔ | ❔ | 🔴 | ❔ | ❔ |  |
| Firefox ext. | 🔴 | ❔ | ❔ | ❔ | ❔ | ❔ | ❔ | ❔ | ❔ | ❔ | ❔ | 🔴 | ❔ | ❔ |  |
| Wasm app | 🔴 | ❔ | ❔ | 🔴 | ❔ | ❔ | ❔ | ❔ | ❔ | ❔ | 🔴 | 🔴 | ❔ | ❔ | 157 / 0 of 221 |

Columns: **F** features of the releases to 26.9; **U** moves across and back, mixed devices sync, side by side nothing fights (decision 73; ships first); **I** upgrade in place of the released app, its store read where it lies (decision 74); **S** secrets, lock, decoy, no dumps; **T** no stand-in or test door; **C** core = rust, building compiler; **P** speed and size; **L** look as the mac app; **M** massive testing; **H** real hardware; **R** store rules; **D** docs, clean build; **E** release build: one command, reproducible, no test door, one file of versions, owner's steps written; **V** re-proved on blood 0.0.27.

## The ten cells that block most, ranked

By what a person could lose or leak first, then by what keeps a platform from shipping at all.

| # | Cell | Why it blocks | What turns it green |
|---|---|---|---|
| 1 | Moves across and back, all platforms (❔) | The hard rule, nothing a released version stored may become unreadable, rests only on runs of 28 December that are not on main | From 26.6 to 26.9 to Blood and back by pairing, backup and emergency kit; mixed devices sync; side by side nothing fights |
| 2 | Secrets: Mac, iPhone, Android, Windows, Linux (🔴) | Disk and screen tell the decoy from the vault | Mends of `vulti-wip/review-secure` and `review-ui-app` on main, `onlooker.py` 0 with one and two devices |
| 3 | Massive testing: the same five (🔴) | The gate was red and was pushed past; nothing since is reviewed | `push.sh` and `slow.sh` green on current main; the 30 December commits reviewed |
| 4 | Core = Rust, all platforms (❔) | No run of the differential on the compiler that builds the apps | The 25 parts, `residue.sh`, `threads.sh` on 0.0.27, 0 wrong (column V too) |
| 5 | No stand-in: iPhone (🔴), with its Features | The device build is text edits over a software-key app | The device app as source on main, with tests of its key path |
| 6 | Secrets: Delete vault, Mac and iPhone (🔴) | A deleted vault stays on disk | The originals removed; a test that looks in both places |
| 7 | No stand-in: Android, Linux, Windows (🔴) | The network identity is a plain file | Each platform's key store |
| 8 | Real hardware: iPhone (🔴), Mac (❔) | Nothing of the newest toolkit or compiler has run on either | The review's Mac list, counts written down |
| 9 | Features: Android, Linux, Windows, extensions (🔴) | Most rows are only part, or owed | `reports/ledger.md` rows to yes |
| 10 | Store rules: every app (🔴) | No privacy manifest (Mac, iPhone), no licence notices, Android unreadable by screen reader, iPhone names a private function | `vulti-wip/review-store` in; manifests tracked; packages carry and show the notices |

## What each cell rests on

### F: Features of the releases to 26.9

- 🔴 Mac, iPhone, Android, Windows, Linux: new messages no release has; nothing new is switched on without the coordinator (`reports/review-2026-12-30/ui-app.md` d1963867)
- 🔴 Mac: behaviour of v26.9 owed (rows 82, 86, 87) (`reports/ui/screens-b.md` c0194985)
- 🔴 Mac, iPhone, Android, Windows, Linux: iroh off in every app (decision 66); iroh session 30 Dec: relay 138/138 on Linux at c1138587 on vulti-wip/review-net, direct paths not begun, unreviewed (`reports/review-2026-12-30/net.md` 6a1aaa6f)
- 🔴 iPhone: the device app is made by text edits; it is not source on main (`reports/review-2026-12-30/apple-docs.md` 07f56fdb)
- ❔ Apple Watch: the new watch views are fixtures; the core watch is earlier work, unproven on a device (`reports/review-2026-12-30/apple-docs.md` 07f56fdb)
- 🔴 Android: most rows only part (reports/ledger.md) (`reports/android/ui-plan.md` f60491f4)
- ❔ Wear: core calls run; the features row by row are part (reports/ledger.md) (`reports/wear/linux.md` 07df62ec)
- 🔴 Windows: rows owed; see reports/ledger.md (`reports/windows/needs-windows.md` d663e17b)
- 🔴 Linux: owed: TPM keys, identity in the keyring, photos of codes, camera, PDF, browser registration (`reports/linux/plan.md` ffa1acf8)
- 🔴 Safari ext., Chrome ext., Edge ext., Firefox ext.: extension rows are part, none fully evidenced (reports/ledger.md) (`reports/ext/report.md` 8820301d)
- 🔴 Wasm app: 110 work, 48 unwalked, 63 stand-in or missing of 221 (`reports/web/demo.md` dc780b5b)

### U: Moves across and back, mixed devices sync, side by side nothing fights (decision 73; ships first)

- ❔ Mac, iPhone, Apple Watch, Android, Wear, Windows, Linux, Safari ext., Chrome ext., Edge ext., Firefox ext., Wasm app: STALE: the upgrade session's runs of 28 December (470,819 values, per the coordinator) are on no branch here; it reruns them now (`reports/decisions.md` 2e7d5d6a)
- ❔ Mac, iPhone: the reviewer did not check that a released device still pairs (`reports/review-2026-12-30/ui-app.md` d1963867)

### I: Upgrade in place of the released app, its store read where it lies (decision 74)

- ❔ Mac, iPhone, Apple Watch, Android, Wear, Windows, Linux, Safari ext., Chrome ext., Edge ext., Firefox ext., Wasm app: nobody has shown it

### S: Secrets, Lock, decoy, no dumps

- 🔴 Mac, iPhone, Android, Windows, Linux: the disk tells the vault from its decoy; mend on vulti-wip/review-secure (`reports/review-2026-12-30/secure.md` 4d36532d)
- 🔴 Mac, iPhone, Android, Windows, Linux: the screen tells them apart too (`reports/review-2026-12-30/ui-app.md` d1963867)
- 🔴 Mac, iPhone: Delete vault leaves the older copy (by reading) (`reports/review-2026-12-30/secure.md` 4d36532d)
- 🔴 iPhone: exports lie in tmp in the clear while Files is open (`reports/review-2026-12-30/secure.md` 4d36532d)
- 🔴 Android: not locked while a system picker is open (`reports/review-2026-12-30/secure.md` 4d36532d)
- 🔴 Windows: picture with the emergency key encoded without a wipe (`reports/review-2026-12-30/secure.md` 4d36532d)
- 🔴 Windows: picture encoders leave the picture in memory (`reports/review-2026-12-30/windows.md` 9c4ad59d)
- 🔴 Linux: a crash can write the open vault to disk (`reports/review-2026-12-30/secure.md` 4d36532d)
- 🔴 Wasm app: no wiping or constant time claimed in a browser (`reports/web/demo.md` dc780b5b)
- ❔ Apple Watch, Wear, Safari ext., Chrome ext., Edge ext., Firefox ext.: nobody has shown it

### T: No stand-in or test door

- ❔ Mac: a screenshot build is told by its name; no sweep of a shipped build for test doors (`reports/review-2026-12-30/secure.md` 4d36532d)
- 🔴 iPhone: main builds with stand-in software keys; scripted mode in entry.blood (`reports/review-2026-12-30/apple-docs.md` 07f56fdb)
- 🔴 Android, Windows, Linux: network identity is a stand-in plain file (`reports/review-2026-12-30/secure.md` 4d36532d)
- ❔ Apple Watch, Wear, Safari ext., Chrome ext., Edge ext., Firefox ext., Wasm app: nobody has shown it

### C: Core = Rust, building compiler

- ❔ Mac, iPhone, Apple Watch, Android, Wear, Windows, Linux, Safari ext., Chrome ext., Edge ext., Firefox ext., Wasm app: 7,120,312 cases 0 wrong, but on 0.0.22; the apps build with 0.0.25 (0.0.27 ordered) (`reports/review-2026-12-30/core.md` ed791296)

### P: Speed and size

- 🔴 Mac: two calls slower than the Rust (measured on Linux); draw 0.1 to 0.2 ms slower; app not beside the released one (`reports/review-2026-12-30/core.md` ed791296)
- 🔴 Windows: 5 of 89 core calls slower than the Rust; app not timed on a PC (`reports/windows/speed.md` 4f75b6a5)
- ❔ Linux: against the released app nothing measured; packages 7.6 MB against 80.2 MB (`reports/linux/plan.md` ffa1acf8)
- 🔴 Linux: the locked start screen draws every frame: 16 s of CPU in 5 idle seconds on a software driver (`reports/review-2026-12-30/linux.md` a51bb258)
- ❔ iPhone, Apple Watch, Android, Wear, Safari ext., Chrome ext., Edge ext., Firefox ext., Wasm app: nobody has shown it

### L: Look as the Mac app

- 🔴 Mac: pinned toolkit draws words thin; glass, pitch, resizing never pictured on a Mac (`reports/review-2026-12-30/toolkit.md` 1c5f29b3)
- ❔ iPhone, Apple Watch, Android, Wear, Windows, Linux, Safari ext., Chrome ext., Edge ext., Firefox ext., Wasm app: nobody has shown it

### M: Massive testing

- 🔴 Mac, iPhone, Android, Windows, Linux: gate red: 9 of 664 tests; onlooker red (`reports/review-2026-12-30/ui-app.md` d1963867)
- ❔ iPhone: the iPhone workspace tests did not finish in 40 minutes (`reports/review-2026-12-30/apple-docs.md` 1ad837e4)
- 🔴 Windows: the pinned 0.0.25 toolkit falls at Lock on a real Windows; mend not taken (`reports/review-2026-12-30/windows.md` 9c4ad59d)
- 🔴 Linux: the toolkit's own Linux tests are red (`reports/review-2026-12-30/linux.md` a51bb258)
- ❔ Chrome ext.: 172 of 172 sites on Linux, at 3f6bfc16 on 0.0.23; not rerun on current main or compiler (`reports/ext/report.md` 8820301d)
- ❔ Apple Watch, Wear, Safari ext., Edge ext., Firefox ext., Wasm app: nobody has shown it

### H: Real hardware

- ❔ Mac: no Mac run of the pinned toolkit or of the two days of work (`reports/review-2026-12-30/toolkit.md` 1c5f29b3)
- 🔴 iPhone: never run on an iPhone (`reports/review-2026-12-30/apple-docs.md` 07f56fdb)
- ❔ Apple Watch: the new views were not run on a watch or simulator (`reports/review-2026-12-30/apple-docs.md` 07f56fdb)
- 🔴 Android: emulator only (`reports/android/ui-plan.md` df21b5e4)
- 🔴 Wear: Linux and an emulator only (`reports/wear/linux.md` 07df62ec)
- 🔴 Windows: TPM and Windows Hello need a real PC (`reports/decisions.md` 281766b9)
- 🔴 Linux: stand-ins for polkit, logind, portal, graphics card (`reports/linux/plan.md` ffa1acf8)
- ❔ Safari ext.: AutoFill and Safari have not run on a Mac (`reports/ext/report.md` 14fefa9b)
- ❔ Chrome ext., Edge ext., Firefox ext.: browsers on a Windows runner reached a test app, not the window; no Mac or Linux browser (`reports/windows/plan.md` 9d60dada)
- ❔ Wasm app: nobody has shown it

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

### D: Docs, clean build

- 🔴 Mac, iPhone, Apple Watch, Android, Wear, Windows, Linux, Safari ext., Chrome ext., Edge ext., Firefox ext., Wasm app: README build steps fail; compiler named three ways; no document says how to build 0.0.25 (`reports/review-2026-12-30/apple-docs.md` 07f56fdb)
- 🔴 Linux: no clean package from main at c513f7a1 (symbol font) (`reports/review-2026-12-30/linux.md` a51bb258)

### E: Release build: one command, reproducible, no test door, one file of versions, owner's steps written

- ❔ Mac, iPhone, Apple Watch, Android, Wear, Windows, Linux, Safari ext., Chrome ext., Edge ext., Firefox ext., Wasm app: nobody has shown it

### V: Re-proved on Blood 0.0.27

- ❔ Mac, iPhone, Apple Watch, Android, Wear, Windows, Linux, Safari ext., Chrome ext., Edge ext., Firefox ext., Wasm app: nobody has shown it

## Citations not on main (not counted)

- wear F: `reports/production/watch-wear.md`
- wear U: `reports/production/watch-wear.md`
- wear I: `reports/production/watch-wear.md`
- wear S: `reports/production/watch-wear.md`
- wear T: `reports/production/watch-wear.md`
- wear C: `reports/production/watch-wear.md`
- wear P: `reports/production/watch-wear.md`
- wear E: `reports/wear/release.md`
- wear V: `reports/production/watch-wear.md`
- watch F: `reports/production/watch-apple.md`
- watch U: `reports/production/watch-apple.md`
- watch I: `reports/production/watch-apple.md`
- watch S: `reports/production/watch-apple.md`
- watch T: `reports/production/watch-apple.md`
- watch C: `reports/production/watch-apple.md`
- watch P: `reports/production/watch-apple.md`
- watch H: `reports/production/watch-apple.md`
- watch V: `reports/production/watch-apple.md`
