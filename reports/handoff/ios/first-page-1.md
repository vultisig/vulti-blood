# Queue entry 15 (a) and (c): the first page and the tests, with Apple's compiler (first-page-1) — DRAFT

2026-12-30. Mac (arm64), Xcode 27.2, iOS 27.2 SDK. A simulator of my own, "BloodIOS-e15" (iPhone 17, iOS 27.2), headless,
shut down at the end, not deleted. EXPERIMENT, test data only. Nothing committed, nothing pushed. Logs, pictures and the one
scratch patch: `first-page-1/`.

## In short

1. `vulti-wip/ios-first-page` (3f25767a) IS on main: an ancestor of it. `main.m` has 338 lines (`wc -l`; the report says 337).
2. `check/first-page.sh`: **faults=0**, at a3e0b89e and again at 8935479c. It is mode 100644: run directly it says
   "permission denied"; through `sh` it runs. `check/watch.sh` is not on main.
3. **Compiler 0.0.23 no longer builds the iPhone entry on main** (output below). With 0.0.25 both builds pass:
   simulator 13,569,536 bytes, device (unsigned) 13,634,360 bytes, stripped. **0 warnings** from `main.m`, `drive.m`,
   `BloodView.m` and `metal_mac.m` under `-Wall -Wextra` in both: there is no warning to quote.
4. A fresh install without a script opens at Blood's **"How Vulti works"** (button "Got it"), light and dark. No "Lab", no
   "Welcome to Vulti", no "Continue" on it. Under the card stand "26.6 (41)" and "software key", drawn by Blood.
5. `first.txt` fresh: 42 steps done and "end", light and dark. `again.txt`: 23 steps done and "end", light and dark. No launch died;
   no new file under `~/Library/Logs/DiagnosticReports` (441 before and after).
6. **The simulator never asks for the shared folder**: that code is compiled out there (`#if !TARGET_OS_SIMULATOR`), so with or
   without the folder the simulator shows Blood's first page. What a phone would show was seen only in a SCRATCH variant (below):
   iOS's own page, white or black, with "Vault unavailable. Unlock and try again." in bold, no button, not the red look.
7. Tests on the Mac: `phone_walk` builds and walks both scripts to their end (exit 0). `blood test app` as the README writes it
   (debug): **64 picked, 0 run, 64 refused** (they do not link for macOS). With `--release`: **64 of 64 passed**, `entry_tests`
   9 of 9 among them. Of the scripts in `check/`: 13 pass, 4 fail, 3 not run (table below).

## What was used, and which commit

| | |
|---|---|
| This repository | the first-page check and both `build.sh` builds ran at **a3e0b89e**; the clone was then pulled to **8935479c** (16:33), where the test workspaces were made and the check ran again. Between the two nothing under `ios/`, `blood/`, `mac/` changed (only `reports/` and `checks/fuzz/corpus`) |
| Compiler | `blood 0.0.25 (#54359f13, store vintage #e480e909)`, fork commit f81cf33e. I had bootstrapped one in scratch from 0.0.23 before the coordinator's `blood-out/all-0.0.25` was named; the two programs are the same bytes (SHA-256 `7e6a0847…7df89b`). From then on `. blood-out/all-0.0.25/env.sh` (read only; cache moved to scratch) |
| Std store | builds and first tests: one made from fork commit f29d7ce1 (`vulti/cloud-ui-0.0.25`, as `ios/lab/README.md` says). Then the coordinator's `std-cab85ffb9` (std of fork commit cab85ffb9: the toolkit pin b403ece4 needs four `std.crypto` wipe functions that f81cf33e's own std lacks). `libapp.a` for the simulator is the same bytes with either (SHA-256 `a376d51a…b1320f3`) |
| Toolkit | `blood-ios-src`, fetched; `workspace.sh` picks b403ece4 by itself under 0.0.25 |
| WORDS | `vulti-watch/i18n/words` (vulti at 3f6bfc16) |

## 0.0.23 on main, whole

`ios/ui_shell/build.sh sim` with `blood-out/all-0.0.23` (pin 1137f818), exit 1 (`logs/build-sim-0.0.23.log`):

```
[load] rejected unbound_name: ui.engine.BLUR_POINTER (app/main.blood) at app/main.blood:446:71
   --> app/main.blood:446:71
    |
446 |     let cancel = ui.engine.HostEvent { kind: ui.engine.EV_BLUR, mods: ui.engine.BLUR_POINTER, a: 0, b: 0, t_ns: now }
```

`handover.md` and the README's first lines still name 0.0.23 and `vulti/ui-ios` at 1137f818.

## The commands of `reports/ios/first-page.md`

```sh
. blood-out/all-0.0.25/env.sh; export BLOOD_SRC=<blood-ios-src> WORDS=<vulti-watch>/i18n/words
sh ios/ui_shell/check/first-page.sh $BLOOD_SRC/pkg/ui          # read: main.m for both targets; first-page: faults=0
nice -n 15 sh ios/ui_shell/build.sh sim $S/fp                   # 40.6 s wall
nice -n 15 sh ios/ui_shell/build.sh device $S/fpd               # 29.3 s wall
FRESH=1 TIME=10 sh ios/ui_shell/run.sh $SIM "$A" fresh          # no script
FRESH=1 TIME=90 sh ios/ui_shell/run.sh $SIM "$A" first ios/ui_shell/scripts/first.txt
TIME=60 sh ios/ui_shell/run.sh $SIM "$A" again ios/ui_shell/scripts/again.txt
```

Each of the three in light, then in dark (`simctl ui appearance`). Both builds say: "the shaders will be compiled at the
app's first start: this toolkit has no ios/build-metallib.sh" (the shader step is on the old pin's branch only), and
"__getdirentries64 is in it".

| Run | Light | Dark |
|---|---|---|
| fresh, no script | picture 1 black, 2 the launch, **3 on: "How Vulti works"** | the same, from picture 4 |
| `first.txt`, fresh | 42 done, `drive: end`; locked at the end ("until Unlock: done") | 42 done, `drive: end` |
| `again.txt` | 23 done, `drive: end`; the login read (tree: amber.example, lamp) | 23 done, `drive: end` |

In no tree of the four scripted runs is "Lab" or "Welcome to Vulti". Pictures looked at by me: fresh light 3, fresh dark 4, the
two no-folder ones. The others are kept in `first-page-1/pictures/` and were not each looked at; the whole sets are in scratch.

## The shared folder missing

As built, the simulator cannot show it: `loadView` takes `storage = @"test"` and never calls `VBReadyFolder`. To see iOS's page
I made a scratch copy of `main.m` with the folder said to be missing (`first-page-1/no-folder-scratch-only.patch`: NOT a mend,
not for main), compiled it with the build's flags (no warning) and linked it with the same objects. One launch each in light
and dark, the app stayed up: a plain system background (white, black) and the one bold sentence in the middle. No button, no
mark, English alone. Not seen: what a return to the app does on a phone, and the real cause on a phone (not run on one).

## Tests (c)

The README's way, in a workspace of `workspace.sh` (13 `*_tests.blood` of `ios/ui_shell`, 64 tests):

| Command | picked | run | passed | failed | refused |
|---|---|---|---|---|---|
| `blood test app` (debug, the default) | 64 | 0 | 0 | 0 | **64** |
| `blood test app --release` | 64 | 64 | **64** | 0 | 0 |
| `blood test app/entry_tests.blood --release` | 9 | 9 | 9 | 0 | 0 |
| `blood build app.phone_walk.main --release` then `walk FOLDER first.txt again.txt` | | | exit 0, 7.1 s; ends at the login's page | | |

Debug refuses every test alike, at the link for macOS (one whole: `logs/test-app-one-refusal.txt`; all 64 names:
`logs/test-app-debug-refusals.txt`):

```
[lower] rejected emit: link exit 1: Undefined symbols for architecture arm64:
  "_OBJC_CLASS_$_QLPreviewController", "_OBJC_CLASS_$_UIColor", "_OBJC_CLASS_$_UIDocumentPickerViewController",
  "_OBJC_CLASS_$_UIImage", "_OBJC_CLASS_$_UIImagePickerController", "_UIAccessibilityIsReduceTransparencyEnabled"
ld: symbol(s) not found for architecture arm64
```

A release build drops what nothing reaches, and links. So on the Mac the answer to (c) is: yes, with `--release`; the README's
plain `blood test app` does not.

The scripts of `check/` (each passing one runs its tests twice, debug and release; counts are per run):

| Script | Result |
|---|---|
| `check.sh`, `first-page.sh`, `voice.sh` | pass (reads of Objective-C; `voice.sh`: 11 localized menu actions) |
| `documents.sh` 3, `downloads.sh` 5, `reminders.sh` 7, `scan-clip.sh` 3, `scan-worker.sh` 5, `theme.sh` 2, `transport.sh` 3, `photos.sh` 5, `hold.sh` 10, `pinch.sh` 3, `words.sh` 2 | all passed, 48 tests, in debug and in release |
| `find.sh ASSEMBLY/pkg/ui` | **exit 2**: 10 picked, 6 passed, 4 refused |
| `item-still.sh` | **exit 2**: 4 picked, 1 passed, 3 refused |
| `sheets.sh ASSEMBLY` | **exit 1**: 0 run, 1 refused at load (`backup_tests.blood` not reached) |
| `bindings.sh ASSEMBLY` | **exit 1**, the same load fault |
| `lifecycle.sh`, `phone-ir.sh`, `toolkit.sh` | not run (the first two are steps of `sheets.sh` and `bindings.sh`) |

The failures, whole (`logs/check/`):

```
find.sh:
refused app.Back follows the exposed Files folder and stops at root: [check] rejected unknown_field: no `picker` field on app.App: it has `sharing`, `sheet_no`, `words`, ... (20 fields) (app.phone_wants_back) at find.blood:22:58 (expr 36)
22 |     if f.s.screen == .Locked { return f.s.using_get() || f.s.picker.page != .None }
refused app.list Escape can dismiss an error, Help or a blurred filter: same as above
refused app.locked, menu and page Escape behavior stays unchanged: same as above
refused app.only an exposed root list can request the extra Escape actions: same as above

item-still.sh:
refused app.cancel is quiet and malformed or missed stills never reach the reader: [check] rejected dot_call: no method `.photo_only` on `app.App` (app.scan_image) at app/picker.blood:21:8 (expr 2)
21 |     if s.photo_only(what) {
refused app.late picker answers never replace another request or a saving form: same as above
refused app.one iOS still reaches the current form and only IDs ask for barcodes: same as above

sheets.sh and bindings.sh:
[load] rejected unbound_name: app.device.Png is not bound; did you mean ui_shell.picture.png? (app/media_queue.blood) at app/media_queue.blood:148:26
148 |     let text = provide { app.device.Png } { app.device.Pictures.code_in(image) } ?? return .None
```

All three look like stand-ins of the checks that fell behind the app (the app itself builds and its 64 tests pass); I did not
mend them.

## For the coordinator

- The README, `handover.md` and `build.sh`'s header should name 0.0.25 and the std store that goes with b403ece4; with 0.0.23
  nothing of `ios/ui_shell` builds on main.
- The README's `blood test app` needs `--release` on a Mac.
- `check/first-page.sh` wants mode 755 (or the report's command a leading `sh`).
- `reports/ios/first-page.md` says 337 lines; main has 338.
- The shader step of `opt-2.md` is lost with the move to b403ece4: every first start compiles the shaders again.
- The "unavailable" page is not in the red look and speaks English alone, as `first-page.md` already says.

## Not done

A phone (nothing was installed or started on one). A return to the app from the "unavailable" page. The three scripts named
above. The pictures of the scripted runs were not compared with earlier ones.
