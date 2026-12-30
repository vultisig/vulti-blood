# Review 30 December: Apple and watch code, documentation, re-use

Area "apple-docs". Range `7ce496e4..c513f7a1` (734 commits). In the area: `ios/` 101 files +6,203/−125, `mac/` 20 files +597/−33,
`blood/apple_glass` +508, `checks/apple-glass` +332, `watch/` 34 files +1,928.

**Main moved while this was written**: 469 more commits by 07:13 UTC (`c00ddcc0`; 594 files, +26,259/−1,202; 32 files of this
area, +1,295/−93, `ios/ui_shell/main.m` now 595 lines). Everything below is of `c513f7a1` unless it says `c00ddcc0`; the later
commits were not read. The two red checks were run again there (finding 1).

**This machine is Linux x86-64. Nothing Apple was built, linked, signed, installed or run.** All of Half 1 is by reading, plus the Linux
checks that the area's own scripts offer. Everything a Mac must still run is under "Needs a Mac".

Compilers used: the pinned 0.0.22 (`#22a8a91f`), and the fork's 0.0.25 built here by `reports/fork/fork-0.0.25/setup.sh` at fork
`f81cf33e` and again at `cf3bd4f7` (`vulti/apple-ui-0.0.25`). Both builds give the same compiler, SHA-256 `901550667b71c4a2…`, the
figure `reports/fork/fork-0.0.25.md:41` records. Their std stores differ (finding 6).

## Findings, most severe first

### 1. Two checks of the area were red at `c513f7a1`; one still is at `c00ddcc0`

- `checks/apple-glass/test.sh`: exit 2, `picked=11 executed=9 passed=9 refused=2`, with 0.0.22 and with 0.0.25.
  `material_tests.blood:46` and `:51` call `phone_shape(Object)`; `blood/apple_glass/views.blood:140` takes `(v, h)` since `fcccac0e`
  (29 Dec, "Integrate Apple Lab 42…", 97 files). The two tests of the capsule and its rounded fallback have not compiled since.
  With the missing argument given as 44.0 one test then fails at `fake.blood:76` (the fake expects a radius of 18; the code gives
  half the height); with 36.0 all 11 pass in debug and release. That mend, the test file only, is on
  `vulti-wip/review-apple-docs` (`b37097cd`). The check itself can fail: in a scratch copy with `mac_transparency` made to answer `true` always, one test fails (8 of 9).
  **At `c00ddcc0` it is green, 15/15 in debug and release with both compilers** (`7498d137` gave the tests their height after
  this review began), so the branch above is no longer needed.
- `ios/ui_shell/check/transport.sh`: exit 2, `refused=1`, with both compilers, **at `c00ddcc0` too**: `unbound_name app.net_identity.Paper`. The block it
  cuts out of `entry.blood` by `sed` now names a layer the script does not copy. Nothing was run by it.
- Green here with 0.0.22: `check/documents.sh` 3/3, `downloads.sh` 5/5, `photos.sh` 5/5, `reminders.sh` 7/7, `scan-clip.sh` 3/3,
  `scan-worker.sh` 5/5 (each in debug and release), `theme.sh` 1/1.
- Both red checks, and most green ones, are built the same way: `sed -n '/^fn name(/,/^}/p'` lifts functions out of the shipped
  file into a mock package. It is what broke here, and a test file's own stale call is found only by whoever runs the script.
  No gate runs them (`push.sh`, `slow.sh` do not name `checks/apple-glass` or `ios/ui_shell/check`).

### 2. The app for a physical iPhone is not source on main; its key path has no test and no log

- `ios/ui_shell/enclave.py` (102 lines, new) makes the device app out of `entry.blood` by some 35 text edits (29 `sub` calls, slices and replaces) when
  `VB_ENCLAVE=1` (`build.sh:13`, `ios/lab/project.sh:13`): it cuts the software keys out (`:7`), puts `app.device_keys.All` /
  `Real` in (`:13-14`, `:32-33`), wires the keychain stores (`:82-92`), the app group (`:47-65`), the network identity
  (`:42-45`) and appends two functions and a layer.
- `enclave.py:87-88` then **deletes every `*_tests.blood` and `phone_walk.blood`** from the workspace. So the 60 tests of
  `ios/ui_shell` (20 files) run only against the simulator form with file-backed keys (`entry.blood:78-97`, "STAND-IN"), in
  `scripted` mode, where `OnPhone` hands nearly every request to the desktop fake (`entry.blood:111-137`). The `!scripted`
  branches and the whole device form are untested.
- `check-device.sh` greps three strings. It passed here on a workspace assembled with `VB_ENCLAVE=1` (exit 0; 0 test files left).
- No report, log or picture of a run on a phone is committed. `git diff --stat 7ce496e4..main -- reports/ios reports/handoff/ios
  reports/mac reports/watch reports/ext` is 186 lines: two handover notes written before the work, and one paragraph of
  `reports/ext/ios.md` about a Linux run. `ios/ui_shell/README.md` (+319 lines) has a dozen lists of what to verify on a device
  and claims one run ("the Linux synthetic suite passed 37 tests", `:188`).
- The same ids are written by hand in six places with nothing that compares them: `enclave.py:83,91`, `mac/ui-shell/keys/TestGroup.h:67-76`,
  `ios/lab/project.yml:28-29,67,93`, the three `.entitlements`, two `.plist`, `ios/ui_shell/build.sh:48-49`; and
  `PHONE_ID`/`PHONE_SHARED` come from a patch kept under `reports/handoff/ios/stage-2/` (`workspace.sh:39`).

### 3. Identity: ids and claims that no decision records

The owner's decisions end at 68 and `reports/decisions.md` has no commit in the range. Against that:

- **iPhone**: `org.vulti.blood`, `org.vulti.blood.autofill`, `.share`, app group `group.org.vulti.blood.shared`, keychain groups
  `243DQ8379V.org.vulti.blood` and `.shared` (`ios/lab/project.yml:28,67,93`; `App.entitlements:9-14`). `ios/handover.md:28-31`
  says the owner chose this and "takeover"; `mac/HANDOVER.md:42` (same day) says the takeover waits for the owner. The brief of
  this review says it was not confirmed.
- **`CODE_SIGN_STYLE: Automatic` with `DEVELOPMENT_TEAM: 243DQ8379V`** on all three targets (`project.yml:29-30,69-70,95-96`).
  `ios/lab/README.md:3` says the generator "does not provision, sign or install". True of the script; the first build of the
  project it writes lets Xcode register those three App IDs and the group on the owner's team. `ios/handover.md:32`: "No signed
  device build and no id registered until the coordinator's entry for it is open".
- **`otpauth:` is claimed by default** on the iPhone (`ios/lab/Info.plist:41-52`, `ios/ui_shell/build.sh:87`) and now on the Mac
  for the id `org.vulti.blood.lab` (`mac/ui-shell/bundle.sh:102`). Before, `bundle.sh` gave it with `--links` alone, with the
  reason written there: the released app claims the scheme and the system hands links to either. `links-test.sh` kept its
  assertion and changed only its sentence; the new default has no test.
- **A new Mac id, `org.vulti.blood.lab`**, folder "Vulti Blood Lab": `TestGroup.h:67`, `AutoFillStatus.m:10-11`,
  `bundle.sh:102-104`, `blood/ui_app/on_mac/real_app.blood:107`. Nothing on main makes `own_name.ID` that value
  (`own_name.blood:10` is `org.vulti.blood.screens`; `may_start` refuses any other), so `real_app.blood:107` is dead code and
  the "Lab" Mac build cannot be made from main. Whatever made it is not committed.
- `mac/ui-shell/dmg.sh` (new) signs with Developer ID, sends to Apple's notary and staples (`--notarize`), and
  `bundle.sh`/`extensions/build.sh` gained `VULTI_SECURE_TIMESTAMP`. `mac/HANDOVER.md:27`: the personal team only. With
  `reports/download-packages.md` this is a release path in a repository whose README says nothing ships.
- Version numbers by hand: `CFBundleVersion` 41 in `ios/ui_shell/build.sh:94` and for the extensions (`:42`), 42 in
  `ios/lab/project.yml:7`, 1 in `bundle.sh:32`.

### 4. A copy of the vault and of the quick key is made at first start, in code named for tests

`mac/ui-shell/keys/TestGroup.h` (119 lines, Objective-C, new) is compiled into the app that ships: `ios/ui_shell/main.m:5,206-211`
and `mac/ui-shell/keys/AutoFillStatus.m:4` (which `app.sh:16` compiles as the object "without the driver").

- `VBUpgradeGroup` copies 24 named files and four `quick*.bin`/`ssh-root.bin` from the app's own folder to the app group's
  (`:99-117`), and `VBTransferQuick` reads the keychain item `quickkey.enclave` and adds it again under the shared access
  group (`:5-35`). The originals stay ("remain for rollback", `:2`). After it there are two copies of a vault's files and two
  keychain items; nothing on main removes the first, and no wipe, erase or "remove this device" path was checked against
  the old place. Not run here; by reading only.
- The accessibility class it writes (`WhenUnlockedThisDeviceOnly`, `:28`) is the one `blood/ui_shell/keychain.blood:115` writes.
  `kSecAttrSynchronizable` is not set on the copy (the Blood side sets it false, `keychain.blood:54`); the default is false.
- On a Mac it falls back to the file keychain when the item is not in the data-protection keychain (`:12-18`).
- It is file handling and key handling written a second time, outside Blood, with one test (`empty-home-test.m`, 42 lines, for
  `VBPrepareEmptyHome` alone; no script builds or runs it). `VBUpgradeGroup` and `VBTransferQuick` have none.
- `blood/ui_shell/keychain.blood`, `blood/ui_keys/*`, `blood/ui_app/core/device_keys.blood` and `net_identity.blood` have no
  change in the range; `auth.blood` one line (`shareable`). `DeviceKeys.swift` +12: on a phone every call refuses any place but
  the enclave. No primitive, format, derivation, nonce or random generation is touched in this area.

### 5. Objective-C grew where the goal is Blood: the iPhone's first page

`ios/ui_shell/main.m` went from 139 to 556 lines (+427/−10). Its first line still says "Everything a person sees is Blood's".

- `:86-203` `VBWelcomeMark` and `:244-375` `welcome:`: a whole first page in UIKit (the mark, orbiting symbols, title, AutoFill
  status and button, Continue). About 250 lines. The Mac has the same page in Blood (`on_mac/real_app.blood:113-190`).
- Its words are English literals in both: "Welcome to Vulti", "Continue", "Enable AutoFill", "Vault unavailable. Unlock and try
  again." (`main.m:287-374`; `real_app.blood` from `:168`). The bundle declares 11 languages.
- Colours are written a second time (`main.m:25`, `:268-273`) beside `app.look`.
- `:36-84` a category on `CALayer` that puts two UIKit buttons over the camera; `:18-31` `VultiBarSurface`.
- The page is gated by a defaults key `AccessWelcome32` (`main.m:340,363,390,397`); the Mac's is `AccessWelcome3`
  (`real_app.blood:25`).
- Swift: +12 lines in `DeviceKeys.swift`, +114 `watch/apple-preview/Canvas.swift` (a drawing adapter for a fixture). No other
  Swift was added. `ios/ext/*.m` +2/−2.

### 6. What the READMEs say ran, against what can be run again

- **watch**: `watch/view/README.md:56` and `watch/apple-preview/README.md:73,101`: "patched 0.0.25 at `f81cf33e` with std
  `e480e909`". With the std store built from `f81cf33e` every watch package is refused at load
  (`unbound_name std.crypto.wipe_spare`, `pkg/ui/a11y.blood:284`): the pinned toolkits (`8b779f47`, `c1defba4`) need two
  functions that fork commit `cab85ffb` (29 Dec 21:10 +04) put back into std. With the store built from `cf3bd4f7` it is as
  the READMEs say: layout 7/7, view 7/7, Wear fixtures 5/5, apple-preview 3/3, each in debug and release where the script
  asks, and the C consumer of `watch.h` ran (`check.sh` exit 0, 82 s). Both stores print the same "store vintage
  `#e480e909`", so that label does not say which std is meant. Not run: `tests/lifecycle.sh` (18 Java checks), `objects.py`
  (105 arm64 objects), anything on a watch or a simulator.
- **The watch does not wrap the Blood core in this work.** `watch/view`, `watch/layout`, `watch/apple-preview`,
  `watch/wear-preview` are a drawn view with fixed examples; `watch/view/README.md:75-80` says so. The paired watch over the
  core is the earlier work (`watch/project.py`, `reports/watch/`), unchanged.
- **iPhone app tests** (`blood test app` in a workspace from `ios/ui_shell/workspace.sh`, 0.0.25, std of `cf3bd4f7`):
  see "Run after this file was first written" at the end.
- `reports/ext/ios.md` (+12): "109 of 109 share and save checks and 60 of 60 AutoFill checks". Not rerun (it needs the
  extension workspace; out of time).
- `blood/apple_glass/README.md`: claims no run. `ios/lab/README.md`: claims none; asks for "iOS 26.2 SDK or later" and two fork
  branches, and does not say how to build the compiler.
- Commit `fcccac0e` is one commit of 97 files, +3,494/−499, for work done elsewhere ("Apple Lab 42"). No log came with it.

### 7. The floor, crash reports, logging (by reading; no finding above "check on a Mac")

- iOS 17.4 everywhere: `project.yml:4`, three `MinimumOSVersion`, `ios/ui_shell/build.sh:12-13`, `ios/ext/build.sh:12-13`.
- iOS 18 symbols are behind `@available(iOS 18, *)` (`main.m:325`, `ios/ext/AutoFill.m:37,48,109,126`). `UIGlassEffect`,
  `UICornerConfiguration`, `NSGlassEffectView` are looked up by name with `respondsToSelector` and fall back
  (`blood/apple_glass/views.blood:96-138`). No strong reference to a newer class was found. Weak linking itself can only be
  seen with `nm -m` on a built program.
- Decision 63: no handler for signals or uncaught exceptions, no MetricKit, nothing written at a crash, in `ios/`,
  `mac/ui-shell`, `watch/`, `blood/apple_glass`, `blood/ui_shell` (searched).
- New output: `NSLog(@"Vulti Blood: %@", why)` at `main.m:419` was there before; `eprintln("Pairing network unavailable")`
  (`entry.blood:232`). No secret in either. The setup link is kept in an `NSMutableData` and zeroed after delivery
  (`main.m:228,237`); the `NSString` and `NSURL` it came from are not.
- Lock in the background: before, an app in a pairing or sharing flow did not lock and never locked later
  (`7ce496e4:entry.blood:360`). Now it locks on the tick that sees the flow end (`entry.blood:829-843`, three tests in
  `background_tests.blood`, two in `entry_tests.blood`). An app that comes back while the flow still runs stays unlocked
  however long it was away; that was so before too. Whether the released app does the same was not compared.
- The screen is kept awake while a transfer code shows (`idle.blood`); documented in the README.
- `ios/ext`: the wipe of a pending save moved into `discard_sheet_task` (owned, not borrowed); one test added
  (`check/sheet_test.c:142-149`). Nothing new is read, logged or shared through the group. Folder now `app.places.Home`.
- Tests whose expectation changed: `entry_tests.blood:10-17` and `scripts/first.txt:4` follow new words of the shared screens
  ("Two devices and an emergency key", "This device"). No test file in the area was deleted.

### 8. Speed and size

Nothing to compare: the area has no speed table that Linux can rerun, and every recorded size is of a Mac or iPhone build.
`mac/ui-shell/app.sh`, `link/clang`, `same.py` and `helpers.sh --lto full` are size work that only a Mac can measure.

## Half 2: documentation

Spot checks were run in a clean clone with 0.0.22. Full detail per claim is in the session's notes; the findings:

1. **`README.md` "Running it" does not run.** `cargo test` (`:69`) exits 101: 13 `Cargo.toml` name a `file:///Users/…` path
   for the reference crate; the workaround is only in `reports/handoff/HANDOFF.md:43-45`. `scripts/loc.sh` (`:81`) exits 1,
   and with `VULTI_REPO` set still exits 1: "no pinned rev for apple_glass" (new package, no pin). `scripts/sizes.sh` prints
   "not built" twice.
2. **Which compiler: three answers.** `BLOOD_VERSION`, `README.md:3,96`, `PORTING.md:91`: 0.0.22 `#609f4152` (a Mac build's
   hash; Linux is `#22a8a91f`, and `verification/run.sh` and `verification/cic/run.sh:8` refuse it). `child-rules.md:38`,
   `blood/ui_app/CONTRIBUTING.md:143`, `checks/walks/README.md:21`: 0.0.23. `ios/lab`, `watch/*`, `android/ui_shell`,
   `checks/net/iroh`: patched 0.0.25. In `*.md`: 0.0.22 ×118, 0.0.23 ×98, 0.0.25 ×65. No document says how to build the
   0.0.25 compiler; `reports/fork/fork-0.0.25/setup.sh` does it in five minutes and is named nowhere a new engineer looks.
   Five `workspace.sh` each choose a toolkit commit by `blood --version`, with five different pairs.
3. **`verification/README.md:88-110` "Reproduction"** cannot run on Linux. `check-evidence.py` passes (95 packages, 234
   contract checks, 3,320 goals: a hash comparison). `cic/run.sh --replay` wants a fork clone though `:110` says it needs
   only the pinned toolchain; `run.sh` wants the Mac hash; `cic/history/test.sh`, `end-to-end.sh`, `reference/transport.sh`
   want paths in a home folder. `cic/storage/test.sh` 6/6. `README.md:40` says 14 QUIC and 14 TLS functions match;
   `verification/reference/transport/README.md:3` says 28 of 35.
4. **`reports/ledger.md` is of main `21ae824`**, 759 commits ago; no commit in the range touched it. Its rebuild
   (`checks/ledger/build.py --ref origin/main`, in a clone) lists 7 citations that no longer hold and lowers iOS "Tested on
   Linux" 3 → 2 and Windows "Built" by 4. The committed table's 11 rows do match `ledger.tsv`.
5. **`reports/decisions.md`**: no commit in the range; nothing above 68, nothing below changed; no document cites a number
   above 68. But `reports/download-packages.md` (30 Dec, `5d2ff2e7`) describes Developer ID signing, notarization, a direct
   download and an App Store upload, which no decision allows; and the two handovers (28 Dec, before the range) state owner
   decisions that have no number (ids, "takeover", the folding phone, red look).
6. **Root documents describe a plan that decisions replaced** and were not touched: `PHASES.md:165-173` (native widgets over
   Blood logic; "no Blood UI work is planned for the watch") against decisions 38, 54, 58 and `watch/view`;
   `PHASES.md:179-186` (no primitive is ported) against `blood/xchacha`, `mlkem`, `mldsa`, `frost`, `p256`, `p384`;
   `PORTING.md:263` ("raises no OS minimum") against the 17.4 floor; `blood/README.md:3` ("Empty until…") against 95
   packages; `README.md:57-64` lists 6 folders of 44.
7. **`reports/handoff/HANDOFF.md`** (25 Dec): "private" (`:24`; it is public); `:111` and `:114` give `group`/`rng`/`sharing`
   as "none yet" and "Done" in one table; quick, sshroot, actlog, sync are described as unstarted and have harnesses now;
   `:148` "No UI work has been started". True in it: the four briefs, the 22 packages, the fork branches.
   `harness-xchacha` was run: 6 tests, 1,000,000 comparisons, 0 mismatches.
8. **Rules disagree** on downloads (`child-rules.md:10-12` and decision 59 allow; `mac/HANDOVER.md:33`, `RULES.md:5`,
   `ios/setup.md:93` forbid) and on ids (`ios/handover.md:28`: `org.vulti.blood` for all; code: `org.vulti.blood.screens`,
   `com.vulti.blood` on Android, `com.vulti.blood.preview` in `download-packages.md:30`).
9. **A home path is in 46 `.md` files** (93 times), `scripts/loc.sh:44` and 13 `Cargo.toml`, against "no home paths".
10. **No root document names a gate.** `push.sh`, `slow.sh`, `steps.py`, onlooker, residue, walks: 0 mentions in `README.md`,
    `PHASES.md`, `PORTING.md`, `HANDOFF.md`, `RULES.md`, `child-rules.md`. They are in `blood/ui_app/CONTRIBUTING.md:129-144`
    and in docstrings. `slow.sh:3` says sixteen minutes, `CONTRIBUTING.md:144` seven. `reports/walks/README.md:19,25` cite two
    commits that are not in the repository.
11. **A new engineer cannot find**: a README for `linux/`, `windows/`, `wear/`, `web-demo/`, `desktop/`, `android-blood/`
    (the steps are in script headers); how to install the pinned compiler; which fork branch each platform's toolkit is;
    how to build `BLOOD_STD_STORE`; one line "run this before a push".
12. Smaller, true: `android/ui_shell` `tests/changes.sh`, `awake.sh`, `feedback.sh` pass with the counts its README gives;
    `checks/ui-driver/test.sh` passes; `checks/net/iroh/node-contract.py` 14/16; all 39 `verification/**/README.md` links
    resolve; `PHASES.md` module line counts hold at `336499a3` except `usage` (294 written, 367), though 41 of 54 harnesses
    now compare against `3f6bfc16`, where the files are 30 to 140% larger.

## Re-use, ranked by lines that would go

Counts are upper bounds from scripts run at main (6-line windows and 30-token runs that also occur in another file; first
copy kept).

| # | What | Where | Lines |
|---|---|---|---|
| 1 | Core modules copied into each package (`sjson` ×14, `p256_mont`, `shares_p384_mont` ×7, `frost_edwards`, `entry` ×7…), kept in step by 14 `sync-copies.sh` | `blood/*/` | 75,166 of 157,648. Old; untouched in the range |
| 2 | Swift bindings twice | `mac/swift/Sources/VultiBlood/VbMac.swift` ~ `mac/swift/DropIn/vulti_ffi.swift` | 5,717. Old |
| 3 | Picture files byte for byte in three packages | `blood/picture*`, `picture_key/gallery` | 3,366. Old |
| 4 | The same `provide { … }` fixture in test after test (226 blocks, 64 distinct) | `blood/ui_app/tests` | 2,549. 65 files touched in the range |
| 5 | `broken.py` and test scaffolding | `checks/net/*` | 785 |
| 6 | 23 `run.sh` and 28 `stage.py` with a shared head | `verification/cic/*` | 769. All new |
| 7 | Blood copied between the app shells | below | 622 |
| 8 | `put_part`, `want`, `offer_of` three times | `blood/ui_app/core/adding`, `export`, `renaming`, `pair`, `flow` | 383 |
| 9 | iPhone first page in UIKit beside the Mac's in Blood | `ios/ui_shell/main.m:86-203,244-375` | about 250, Objective-C |
| 10 | Version-pin preamble | 28 `harness-*/*.sh` | 176 |
| 11 | AutoFill extension, iPhone and Mac | `ios/ext/AutoFill.m:23-50,96-131` ~ `mac/ui-shell/extensions/AutoFill.m:67-100,185-220`; `sheet_ext.blood:77-90` = `fill_ext.blood:182-196` | 162. Old |
| 12 | Test shell boilerplate | 41 `android/ui_shell/tests/*.sh` | 157. New |
| 13 | `workspace.sh`: the `origin.patch` block five times, pin choice five times, the `@DEPS@` heredoc twice | `blood/ui_app`, `android`, `ios`, `linux`, `windows` | about 55 |

Row 7 in parts:
- `android/ui_shell/entry.blood` (681) ~ `ios/ui_shell/entry.blood` (901): `Lanes`, `let_go`, `pictures`, `sized`, `Hand` the
  same; `App.ticks` three times (also `blood/ui_app/main.blood:94-103`); `soft` twice; `hand`, `Kept`, `ended`, the opening
  function at 0.6 to 0.8. About 63 lines word for word and 110 near. One `blood/ui_app/phone_entry.blood`.
- `on_threads` and the road's opening in `on_mac/real_app.blood:79-103`, `linux/…/real_app.blood:52-75`,
  `windows/ui_shell/real_app.blood:106-129`, `main.blood:106-127`: about 100.
- A day number to a date, six times (`core/backup.blood:96`, `core/words.blood:173`, `screens/b_model.blood:18`,
  `ui_shell/reminder.blood:29`, `ui_shell/words_tests.blood:15`, `linux/…/trash_linux.blood:16`): 56. `core/dates.blood` exists.
- State machines with no UIKit in them that live under `ios/ui_shell` (`hold`, `pinch`, `idle`, `frame_clock`, `selection`,
  `save_stage`, `format`: 204 lines) while Android has the same inline (`entry.blood:17-18,394-397,653-681`). Placement:
  `blood/ui_app/phone/`.
- Not duplicated: `watch/layout` is already the one package that `watch/view`, both previews and Wear use.

### Platform words outside `blood/ui_app/core/os.blood`

- Direct comparisons with one OS in shared `blood/ui_app` (not tests, not `os.blood`): **55 lines now, 2 at `7ce496e4`**.
  `this_os.OS` is read 29 times (1 before); `App.iphone_list()` (`state.blood:737`) is called 35 times (0 before).
- By file: `screens/entry.blood` 10, `state.blood` 8, `screens/way_in.blood` 6, `screens/list.blood` 5, `screens/pills.blood` 4,
  `screens/look.blood` 3, `groups/sharing.blood` 3. The literal `{ 44.0 } else { 48.0 }` nine times.
- Worst: `screens/entry.blood:103,48,108,397`; `state.blood:690-702,732,784`; `state.blood:1063` and
  `groups/sharing.blood:1104-1110`, `screens/inbox.blood:60,73` (behaviour, not layout); `screens/look.blood:38`;
  `core/words.blood:148` (a word that `os.blood`'s table already has).
- `blood/ui_shell` (47 files, 732 code lines with Apple words) is the Mac's services under a name that does not say so; the
  iPhone build rewrites it (next section).

### Patches and rewrites applied at build time where a shared change would do

- `android/ui_shell/*.patch`: 11 patches, 543 lines, 79 hunks, onto shared `blood/ui_app` and `blood/ui_shell`
  (`workspace.sh:35-53`); 9 are new. `scan-paste.patch` adds a field `handset` that is `Os.phone()`.
- `linux/ui_shell/patches`: 3 (75 lines); `ui_shell-camera.patch` is the same change Windows appends with `cat >>`
  (`windows/ui_shell/workspace.sh:41-48`) and Android makes with `sed` (`workspace.sh:57`).
- `windows/ui_shell/patches`: 3 files (772 lines) that no script applies; two no longer apply, one is already in main.
- `ios/ui_shell/workspace.sh:65-132` (+112 in the range): 13 text replacements in the toolkit's `objc` and in `blood/ui_shell`
  (`shareable`, a selector, `side * 2` to `* 3`, the camera's mirror), a regex that strips `@c_fn` roots, about 60 selectors
  pushed into a manifest. And `enclave.py` (finding 2).
- `linux/ui_shell/workspace.sh:71-82` rewrites the shared `app/main.blood`; `windows/ui_shell/workspace.sh:37` rewrites every
  `app/core/*.blood` with `sed`.
- `reports/handoff/ios/stage-2/4-app-own-name.patch` is a build input under `reports/`.
- `blood/ui_app/origin.patch`, `field-tabs.patch`, `verification/cic/toolchain/*.patch` (3, on the prover) need a change in
  the fork, not here.

## Needs a Mac

From a checkout of main, with the 0.0.25 compiler and the std store of fork `cf3bd4f7`, `BLOOD_SRC` a fork clone, `VULTI` the
reference checkout. Test vaults and a test phone only.

```sh
# 1. the first experiment app's and the released app's ids must not be on the device or Mac used, or say which are
sh ios/ui_shell/build.sh sim /tmp/vb-sim && sh ios/ui_shell/run.sh /tmp/vb-sim scripts/first.txt scripts/again.txt
sh ios/ext/build.sh sim /tmp/vb-ext
sh ios/lab/project.sh "$HOME/VultiLabBuild"       # then read the generated project before any build: signing is Automatic
xcodebuild -project "$HOME/VultiLabBuild/xcode/VultiBlood.xcodeproj" -scheme VultiBlood -sdk iphoneos CODE_SIGNING_ALLOWED=NO build
# 2. the floor and what is linked
xcrun nm -m "<app>/VultiBlood" | grep -c 'weak external'; xcrun otool -l "<app>/VultiBlood" | grep -A3 LC_BUILD_VERSION
xcrun otool -L "<app>/VultiBlood" | grep -i swift
codesign -d --entitlements :- "<app>" "<app>/PlugIns/"*.appex
plutil -p "<app>/Info.plist" | grep -A6 CFBundleURLTypes
# 3. on an iOS 17.4 simulator and an iOS 26 one: start, unlock, the bar's material, AutoFill settings button
# 4. the migration, on a test phone that had the earlier build with a test vault:
#    both folders (the app's own and the group's) listed by name and size before, after, and after an erase; the two keychain items by name
clang -fobjc-arc -framework Foundation -framework Security mac/ui-shell/keys/empty-home-test.m -o /tmp/eh && /tmp/eh
# 5. the Mac
BLOOD_SRC=… BLOOD_STD_STORE=… mac/ui-shell/app.sh --driver /tmp/vb-mac          # same.py: "not the same: 0"
sh mac/ui-shell/links-test.sh; sh mac/ui-shell/screens-test.sh
mac/ui-shell/bundle.sh --screens --exe /tmp/vb-mac/vulti-ui --out /tmp/vb-bundle --no-sign
sh checks/apple-glass/test.sh                                                    # red today (finding 1)
# 6. the watch
sh watch/apple-preview/check.sh "$(mktemp -d)"                                   # Swift type-check of Canvas.swift, watchOS 10.4 simulator
```

Also only on a Mac or device: every "verify on a physical device" list of `ios/ui_shell/README.md`; the sizes of the iPhone
app and the Mac bundle against `reports/handoff/ios/opt-1.md`, `opt-2.md` and the 13,578,671 bytes of `vulti-wip/mac-size`;
start-up time; that no crash report is written (decision 63) by a forced trap.

## Not checked

- Anything built for or run on Apple hardware or a simulator; signing; what Xcode registers; weak linking in a binary.
- `mac/ui-shell/same.py` (138 lines), `link/clang`, `app.sh`: read, not run. `dmg.sh`: read.
- `ios/ui_shell/*_ios.blood` (media, photos, documents, camera, scan layer, reminder, pages, preview, activity, folder: about
  1,170 lines) and `picker*.blood`, `media_queue.blood`, `links.blood`: skimmed for logging and wipes only, not read line by line.
- `blood/ui_app/core/places.blood` (+219; the two-folder "home" that every Apple target now opens through) and
  `vault_route.blood`: not read; they decide which vault is opened and belong to a reader of the shared app.
- `watch/wear-preview` Java and `tests/lifecycle.sh`; `watch/apple-preview/objects.py`.
- `ios/ext/check/test.sh`; `ios/ui_shell/check/{bindings,hold,pinch,sheets,voice,words,lifecycle,toolkit}.sh` (they take an
  assembled workspace or a toolkit checkout as an argument).
- Whether the released app behaves as the lock deferral, the `otpauth:` claim and the first page do: no reference checkout here.
- The fork branches `vulti/apple-*-0.0.25`, `vulti/ios-paste-0.0.25`: only that the pinned commits exist and which std they need.
- Docs: `reports/handoff/main-session.md` (1,030 lines), `reports/handoff/cloud/*`, `briefs/*` beyond path existence; kernel
  replay of the proofs; `cargo test` beyond `harness-xchacha`; any speed or size figure.
- Re-use: duplicates below 30 tokens or across languages; `reports/` and `vectors/` were left out of the scans.

## Run after this file was first written

Both on workspaces assembled from `c513f7a1`, compiler 0.0.25, std store of fork `cf3bd4f7`, three jobs, 4 cores.

- `blood test app` in the iPhone workspace (simulator form, the 60 tests of `ios/ui_shell` among the app's): **no result**. It
  was stopped by its limit after 40 minutes (108 minutes of processor time) having printed nothing. Neither passed nor failed
  here. `ios/ui_shell/README.md` gives no duration for it.
- `blood check app` in the workspace assembled with `VB_ENCLAVE=1` (the device form of finding 2): **ok**, 1 min 52 s, nothing
  rejected. So the device form type-checks on Linux. It was not compiled for `ios-arm64`, linked or run, and it has no tests.

## For the owner to decide (nothing here was changed)

Three things that only the owner can settle. Each is described above; this is the short form.

1. **How the iPhone app for a real phone is made** (finding 2). It is not a file on main: `ios/ui_shell/enclave.py` makes it out of
   the simulator's `entry.blood` by some 35 text edits when a device build is asked for, and then deletes every test file from that
   workspace. What it swaps in is the part that matters most on a phone: the Secure Enclave keys, the two keychain stores, the app
   group, the network identity. It type-checks on Linux; it has no test, and no run on a phone is recorded. The choice: keep it as a
   rewrite, or have the device form written as source beside the simulator's (a layer chosen at build time) so that the same tests run
   against both. The second is the larger piece of work and touches the shared entry.
2. **The names the apps go out under** (finding 3). On main today: the iPhone app and its two extensions as `org.vulti.blood`,
   `.autofill`, `.share`, with the group `group.org.vulti.blood.shared`, signed automatically on team `243DQ8379V`; a Mac id
   `org.vulti.blood.lab` that nothing on main produces; the Mac's screens app as `org.vulti.blood.screens`; Android as
   `com.vulti.blood`, and `com.vulti.blood.preview` for a sideloaded build (`reports/download-packages.md:31`). The iPhone project
   and the Mac's `lab` build claim `otpauth:` links without being asked, which the released app claims too, so on a device with both
   the system chooses. One handover says the owner decided `org.vulti.blood` everywhere and the takeover; the other says the
   takeover waits for the owner. What is needed is one line per platform in `reports/decisions.md`: the id, the group, whether it
   may claim `otpauth:`, and whether automatic signing may register it.
3. **`reports/download-packages.md`** (30 December). It describes a release: Developer ID signing with secure timestamps and
   notarization (`mac/ui-shell/dmg.sh --notarize`), a direct download, a Mac App Store upload with App Sandbox, a signed Android
   package to sideload, and a folder of checksums. The scripts for the first and the fourth are on main. The README and the rules
   say nothing ships and that only the owner's personal team signs. Either a decision allows previews to be handed out (to whom,
   signed by which team, under which name), or the page and `--notarize` go.

## Mended on `vulti-wip/review-docs` (for the gate; nothing of it is on main)

Seven commits, each its own, as `vulti-admin`:

| Commit | What | Red before, and what was run |
|---|---|---|
| `8d056a2d` | `ios/ui_shell/check/transport.sh` compiles again (stubs for the live road and the keychain's stand-in) and asks a third case | refused at load before; 3 of 3 in debug and release on 0.0.22 and 0.0.25; a broken copy of `entry.blood` fails it |
| `37c057b5` | The ledger rebuilt from main; the seven claims whose cited line had moved are cited anew | rebuilt as it stood it dropped 7 cells; now none: Mac built 208 → 209, Windows part +192 → +193. `checks/ledger/seen` not moved |
| `a61812d5` | `Os.target(pointer)` in `core/os.blood`: 13 places no longer compare the system to choose 44 or 48 points | `blood check app`; 22 of the 23 tests named "target" |
| `c2925ff5` | `Os.pad()`: 8 places no longer compare with an iPhone to choose 20 or 10 points | `blood check app`; 97 of 99 tests named target, list, inset or field |
| `3f18bec7` | README "Running it" from a clean checkout: the reference by its public URL in 13 `Cargo.toml` and two locks; `scripts/build-blood.sh` builds what the root harnesses load; `scripts/loc.sh` runs; the order written down | `cargo test` stopped at the first dependency and `loc.sh` at its first line. Now, with 0.0.22: 270 tests passed in 164 suites, 1 failed for want of a Vulti clone beside the checkout (passes with one), and `picture_key`'s differential was still running after more than an hour |
| `d3347368` | `BUILDING.md` and `scripts/pins.sh`: the page names no version or commit, the script reads them from `BLOOD_VERSION` and each `workspace.sh` | `scripts/pins.sh --check` exit 0 |
| `634c1e27` | Three patches under `windows/ui_shell/patches` that no script applies are removed (772 lines) | one was in main already, two applied neither way |

`checks/apple-glass/test.sh` needed nothing: main mended it (`7498d137`), 15 of 15.

**Two tests of the shared app are red on main** with the fork's 0.0.25 on Linux, with and without these commits:
`blood/ui_app/tests/menu_caption_tests.blood:25` ("Fitted menu rows keep their full translated name, role and target") and
`blood/ui_app/tests/list_keys_tests.blood:66` ("keys in the list: each row in its turn…"). Not mended: they are the screens' own.

**Not done of what was asked**, and why:
- Of the direct comparisons with one system in shared `blood/ui_app` (about 100 lines on main now, 55 at `c513f7a1`, 2 before the
  range) 21 are behind the seam. The rest are layout numbers of one screen each (`screens/entry.blood`, `look.blood`, `pills.blood`,
  `way_in.blood`, `d_docs.blood`), three behaviours (`groups/sharing.blood:1104-1110`, `screens/inbox.blood:60,73`,
  `state.blood:1078`) and `core/words.blood:148`. Each wants a name in `os.blood` chosen by whoever owns that screen, and the app's
  whole test run, which did not end in 40 minutes on this machine; main also changed these files 469 times in the hour.
- The 11 Android and 3 Linux patches are untouched. Each becomes a change of the shared screens for every platform and has to pass
  `push.sh` and the Android workspace's tests with the SDK; none was attempted without that. Suggested order, smallest first:
  `preview-crawl.patch` (6 lines, a test), `ui_shell-token.patch` (13), `page.patch` (20, a default of 0), `scan-paste.patch` (26:
  its field `handset` is `Os.phone()`), then `ui_shell-camera.patch` together with what Windows appends and Android edits for the
  same struct.

**Under `reports/handoff`, for the tidy-up**: scripts read `mac/first-build-probe-3/scripts` (`blood/ui_app/walk.sh`, `pair.sh`,
`devices.sh`, `checks/net/road/app-mac.sh`, `checks/windows/fill.sh`, `never.sh`), `mac/ui/reference/frames`
(`blood/ui_app/frames.py`), `mac/baseline-features.md` (`checks/ledger/build.py`, `web-demo/rows.py`) and
`ios/stage-2/4-app-own-name.patch` (`ios/ui_shell/workspace.sh`, `ios/ext/lib.sh`); the ledger's `checks/ledger/evidence.tsv` cites files there by
path (`ios/sim-1.md` 178 times, `mac/ui/` 149, `mac/road-mac*.md` 26, `mac/baseline-mac.md` 9, `ios/watch-1.md` 6), so a move
needs those rows moved with it or the cells are dropped. Everything else there (`cloud/`, `briefs/`, the rest of `mac/`,
`ios/` and `ui/`, the handover notes) is finished evidence that only comments and other reports name.
