# Mac session: the night of 26 to 27 December, entries 13 to 27 (Done, and Needs the owner)

The Mac session's permission check refused pushes from entry 13 (01:16 +04, 2026-12-27) until the owner allowed them
at about 06:30. These lines belong under "Done" and "Needs the owner" of QUEUE.md; they were kept here so that
QUEUE.md could go on being pulled. Where a line says "NOT pushed" or "uncommitted", that was so until this commit.

- **13. Core from main, signed app rebuilt** (and 9's remainder): done at 01:16 on 2026-12-27, report written
  (`core-from-main.md`), but NOT pushed: the Mac session's permission check refused that push, and it was not tried
  another way. It waits for the owner. The short result went to the cloud session by message.

- **15. Tailcat again, and the relay choice**: done at 01:50 on 2026-12-27, report written (`relay-again.md`), NOT pushed:
  the Mac session's permission check now refuses pushes of reports too. The short result went to the cloud session by
  message. Later entries are written here and in their reports in the same way until the owner allows the push.

Next: 11 with 16, 17, 12. Was running: 15.
- **Reports from entry 13 on are not pushed** (also `relay-again.md` and `relay-again/` of entry 15, and what follows): the
  Mac session's automatic permission check refused the commit and push of
  `core-from-main.md`, `core-from-main/` and the app branch `vulti-wip/first-mac-build-13` ("sensitive information
  leakage"; the folder holds a diff of `residue_sharing.py`, whose made-up test texts look like keys). The files are in
  the Mac's checkout, uncommitted. The owner says whether to push.
- **The new signed app** (entry 13) is built but not launched: quit the running Vulti Blood first, then open the one under
  `e13/dd/Build/Products/Release/` in the Mac session's scratch folder (a temporary folder). Unlocking needs a person.
- **A decision** (entry 13): the app's own Swift values keep short passwords in memory after a lock, with every core.

- **21a. Bonjour again**: `bonjour-mac-2.md`. `checks/net/bonjour/mac.sh` twice at main `28499ba3`: ten `ok` and "all as
  expected" both times.
- **25. macOS's own responder from Blood**: same report. `mac/ui-shell/nearby/mac.sh` twice: 15 of 16, the failing line
  both times "Apple hears the goodbye"; with `sleep 1` made `sleep 5` in a scratch copy, 16 of 16 once: the removal is
  printed some seconds after Blood's program ends, not within one.
- **19 again, and 23**: `ui/system-mac-3.md` and `ui/system-mac-3/` (with `menu-words.tsv`, 550 lines). Toolkit `be6544f2`:
  clang no output, tests 37 of 37 and 94 of 94, main's probe builds as it is. `sysprobe check` twice: "47 ok, 2 failed":
  "memory: nothing of the pictures' mark before a picture came" (6 pieces in a stack region) and "picture dragged to a
  program: another process gets every byte" (nothing from Blood's provider). `parts.sh`: 173 MB with the first empty pass,
  128 to 132 with the copy pass into the glyph atlas each frame, 16 with `fs_blur`, 8 with `quad_fs`; gone 1 to 1.5 s
  after the last frame, at once when the queue is let go. `parts.sh` and `menuwords.sh` are mode 100644 on main.

- **11. Accessibility, parts 1 and 2**: `ui/a11y-mac.md` and `ui/a11y-mac/`. Toolkit `be6544f2`, upstream compiler. clang on
  `shell_mac`, `a11y_mac`, `metal_mac`: no output; `ax.swift` compiles as written. Tests 9 of 9, 28 of 28, 38 of 38.
  `run.sh` as written, twice: 22 yes, 2 NO ("the tree differs, above"; "it offers AXScrollToVisible"). Cause:
  `accessibilityActionNames` in `pkg/ui/mac/a11y_mac.m` calls `[super accessibilityActionNames]`, which
  `NSAccessibilityElement` does not have (unrecognized selector), so every element answers the question for its actions
  with error -25200; the toolkit's own tests do not catch it. With a mend in scratch (`a11y_mac.diff`): 24 yes, twice,
  the tree the same as Linux's. "No attribute of any element holds the secret": yes in all four runs. Scroll request:
  `AXScrollToVisible` sent by name arrives and all twenty sampled rows are reached; whether VoiceOver sends it needs a
  person. Text size: no setting found to read (`NSFont` body 13.0, SwiftUI `dynamicTypeSize` large).
- **16. Secure part**: `ui/secure-mac.md` and `ui/secure-mac/`. Fork compiler, std store built in scratch. clang: no output.
  Tests 37 of 37 and 73 of 73. `probe.sh check` as written, twice: 43 PASS, 1 FAIL: "all 300 are there", the script's
  own fault (macOS `grep` refuses `x{300}`: "maximum repetition exceeds 255"); with that one line mended
  (`probe_sh.diff`): 44 PASS, "all passed", twice. "revealed: still the one copy" and "dots again: still the one copy"
  pass in all four runs. 300 letters at once take 2,501 to 2,516 ms. After the trap: no copy, secure input off, no guard
  process left. The probe uses a pasteboard of its own name: the general clipboard was not replaced. Crash and kill with
  a real pasteboard were not run (the script only traps).

Next: 24, 26, 27, 22, 17, 21b, 12.

Needs the owner, new: a11y parts 3 to 5 (input methods, moving the text size, VoiceOver); secure.md section 3 (twelve
points, among them the kill with a real pasteboard).

- **24. Render again**: `ui/render-mac-2.md` and `ui/render-mac-2/` (52 text files, with `shell_mac.diff` and `probes/`).
  Toolkit `e6f49289` (before) and `5f311d57` (after), upstream compiler.
  **Stale picture: yes, one kind, in "after" only**: at a new process's first spinner hand-over to macOS, Blood's last
  drawn arc sometimes stays still under the arc macOS turns (a closed, motionless ring until the next frame): 8 of 32
  launches; later hand-overs in the same process 0 of 60; with holding back switched off (`if (false &&`) still 6 of 13,
  so holding back is not the cause. Probable cause, read only, not tested: an earlier frame queued with
  `presentDrawable` reaches the display after the frame presented with the window's transaction. No frame wrongly held
  back was found (34 pictures compared pixel by pixel).
  Forecasts: hand-over 24.3 to 24.9 ms (forecast 24.4, before 32.0 to 32.3, Swift 24.5): closed. Window server in `type`
  9.1 % (forecast 7 to 10, before 35.6, Swift 6.6): closed. `ring` app CPU 5.4 % (forecast 4 to 5, before 8.3, Swift
  5.3) and window server 19.6 % (forecast 17, before 36.1, Swift 22.8): outside the forecast by 0.4 and 2.6 points,
  level with or under Swift; "after" shows about 60 pictures a second in `ring`, Swift 120.
  "after" does not compile on macOS as written: 20 errors in `shell_mac.m` (needs `QuartzCore/CAAnimation.h` and
  `QuartzCore/CAShapeLayer.h`; mended in scratch, `shell_mac.diff`); iOS simulator and iPhone SDK clean. With the mend,
  tests 41 of 41 and 133 of 133.
  New loss in `push`: 4, 6, 6 late frames (before 0, 0, 0; holding back off 1, 0, 0; Swift 10, 6, 10): the second frame
  after a held-back pause. `spin`: app CPU 0.1 % (before 8.0, Swift 0.6), window server 22.4 % (before 35.1, Swift
  8.6), memory not at rest: 218.5 MB (before 225.7, Swift 17.6). Typing 300 letters paced: plain 45 to 138 ms, secret
  53 to 197 ms (before 1,500 to 2,151; Swift 145 to 161); with `--at-once` still 2.5 s on both commits.
  Weak points: the two system dialogs covered about 22 % of Blood's window and 12 % of Swift's; the Mac was not strictly
  idle; two of 96 Instruments recordings overran. Not run: `ui-smoke` and the checklist (no script), another display
  scale, anything needing a hand.

Needs the owner, new: close the two dialogs, then `ring`, `type` and `spin` are repeated; dragging a window edge,
trackpad scrolling and live clicks.

- **26. The Blood screens' window, first time on a Mac**: `ui/screens-mac.md` and `ui/screens-mac/` (`isolation.diff`,
  `mend-box.diff`, `owner-log.diff`, `tests-doors.diff`, `tests.txt`, `drv.m`). Main `39020c0f`, toolkit at
  `workspace.sh`'s `PIN` `76892265` (NOT `969c6db7`), upstream compiler.
  **First: as written the program must not be started in a bundle on this Mac.** It does not keep to the folder it is
  given: it would delete and replace `browser.sock` and `agent.sock` under `Application Support/Vulti Blood/` (the
  running signed app has both open), uses a real keychain item (`org.vulti.blood.shared`, account `get.throttle`, not a
  secret), and makes itself a login item when the SSH agent is turned on. It was never launched that way. The window
  rows were run on a scratch copy patched to keep everything in the test folder (`isolation.diff`). The signed app's
  sockets are unchanged and it still runs.
  Links at the first try: 0 compile errors, 0 link errors; stripped 12,042,917 bytes (Linux 6,545,672). The window
  opens; "the Mac tells nothing" was not said. No trap, no crash report, no permission question.
  Section 6: 7 pass, 1 fails as written, 3 not run. Row 1 PASS (640 by 760, minimum 460 by 600, place remembered; moved
  by the accessibility interface). Row 3 PASS (a named clipboard). Row 4 PASS (comes back locked; reopened with `open`,
  not a Dock click). Row 5 PASS. Row 6 PASS (60 s with `AFTER` changed in the workspace copy; 899 s with the real 15
  minutes). Row 7 PASS for posted moves; pointer over another app by reading only. Row 11 PASS (5.12 s, window kept
  drawing, picture drawn in the same millisecond). **Row 10 FAIL as written: after each unlock the window draws once a
  second at rest until something else happens (about 30 drawings in 30 s), and until then the locked device's activity
  and what AutoFill left are not read.** One-line mend in scratch (`mend-box.diff`): 0 drawings on the list, about one
  a second with a code; 60 s cost 0.028 s and 0.166 s of processor time. Rows 2, 8, 9 not run (system setting, sleep,
  screen lock).
  Section 2, unpatched: tests 279 of 283 and 6 of 6 slow (the 4 failures: the tests' socket path is too long for macOS;
  with a short path 5 of 5); walk 488 and 2 (expected 487 and 3; both known); pair 185 and 0; 10,000 logins 33 and 0,
  Open 3.3 s, Save 1.3 s.
  Smaller: a secret field reads a posted key event's key code, not its text; `drop.png` is not noticed while the window
  is at rest.

Needs the owner, new: screens rows 2, 8, 9 and the by-hand parts of 1, 4, 7, with the build `b-owner` in the Mac
session's scratch folder `mac3/e26/` (isolation and mend in it; a restart may clear the folder); steps in
`ui/screens-mac.md`.

- **Links (`otpauth`) note**: no bundle was made with `bundle.sh` from `0a0f7032` to `ddcff33d` on this Mac. Launch
  Services' list (read only, 2026-12-27 05:30 +04) names no Blood bundle and nothing under the scratch folder for
  `otpauth`; the claimants are the real Vulti builds and Apple's Passwords. Nothing to unregister.

- **27. Why search is slower on the Mac**: `speed-mac.md` and `speed-mac/` (23 text files). Library from main `b878bedd`,
  fork compiler, load 2.0 to 3.5. **Neither 0.44 nor 2.** Blood / Rust in the core alone, three `typed` runs, 10,000
  logins: "mail" 1.13 (325.1 µs against 287.5), "a" 1.44 (1.09 to 1.53; the spread is mostly the Rust's), "amber" 0.27.
  At 1,000: 1.48, 1.46, 0.48. Of the app's 0.38 ms gap on "mail" the core accounts for 0.04 ms: the rest points to
  Swift reading the answer (a subtraction across two core versions, not a measurement). The core is also slower on
  arm64 than it should be: from Linux to this Mac the Rust's "mail" went 781 to 288 µs, Blood's 332 to 325. With
  `--clang`: "mail" 1.08 to 1.09. Where Blood's time goes (`sample`, Time Profiler): the bisection in `Pieces.find`
  (`mac/blood-ffi/list.blood`) 59 % of "a" and 29 % of "mail" (after every hit it bisects all remaining rows);
  a hit in `std.bytes.find` (`std/bytes/ops.blood`) about 27 % of "mail" (after a hit in a 128-byte step the arm64
  code moves vector lanes a byte at a time, 248 `umov.b`/`mov.b`).
  Store rebuild, 10,000 logins, three runs: `quick-rebuild.patch` is NOT in main; it applies cleanly to a scratch copy.
  No memo yet: Rust 264 ms, main 658 (2.48), with the patch 197 (0.75). A memo of all: Rust 262, main 468 (1.78), with
  the patch 142 (0.54). The patched library's answers were not checked against the Rust. Unexplained: main's gap is
  about 390 ms here but 141 to 221 ms in the app.
  Rows over 1.05, one unfiltered run on main: 10 of 74 (`QuickStore.rebuildWith` 2.44 and 1.76, `Vault.fromBytes` 1.92,
  "mail" 1.46 and 1.13, "a" 1.22 and 1.08, `HiddenPicture.hide` 1.10, `EmergencyKey.fromPicture` 1.08,
  `emergencyGalleryPicture` 1.06). `siteLabels` is now 0.69 (was 2.24). Not run: the Swift side of a search.

- **22. The Swift app's own messages, recorded**: `screens-c.md` and `screens-c/` (`swift.txt` 3,648 lines, screened;
  `compare.txt`, `exit-codes.txt`, `members-mend.diff`, `build.sh`, `record.sh`). Scratch clone of vulti at `3f6bfc16`
  (origin removed), harness built with `swiftc` as in probe 2.
  **Stopped first, as the entry says:** `record.patch` as written can print more than names, kinds and lengths in one
  case: `members` is in its `open` set and every string under an open key is printed whole; in automatic sync
  `device_same` and `device_package` carry `members: [{id, identity, key}]` (public keys, 65 bytes). By reading the six
  runs do not reach it. Recorded only with a one-condition mend (`members-mend.diff`: strings under `members` as
  lengths); the patch as written was never run. `members` came 8 times, each `[1,2,4]`, none with strings.
  The patch compiles as written, 0 errors. Six runs, without and with the tap: all exit 0, 285 checks ok, 0 FAIL.
  `compare.py`: exit 0, 38 findings: **a fault 0**; "Swift alone also sent it with" 11 (`done` 4, `roster` 3,
  `confirmed`, `dealing`, `dealings`, `delta` 1 each; none is `tc`, `tcs`, `addrs`); "only Swift sent it" 12 (emergency
  key and its picture 9, `sketch`, `fp`, `changed`); "other lengths" 14 (names 11; `delta`, `log`, and `done`'s `key`:
  1,739 to 1,748 bytes in Swift, 1,754 in Blood, cause not traced). Only Blood sent `summary`.
  **News about the Swift app:** when a device cannot save its vault, the `error` it sends the other device carries
  macOS's whole error text (`Connection.swift` 453); twice in `key-change` that text (666 and 670 characters) held the
  full path of the vault's slot file (in the real app: the Mac user's name; the file's name is the slot tag, not a key).
  Sent sealed, to a paired device. Not mended. For this, 13 `error` reasons in `swift.txt` are replaced by
  `'<N chars>'`; the raw record stays in scratch and is not for committing.

- **17. Shell, the second round**: `ui/shell-mac-3.md` and `ui/shell-mac-3/` (27 text files). Main `610dfc45`, fork compiler,
  built in a scratch copy: `build.sh` unchanged, 67 of 67 tests, no linker message, probe 849,803 bytes;
  `broken-copies.sh` 118 of 118. Bundle without `--links`, id `org.vulti.blood.probe`.
  **`fetch`**, once bare and once from the bundle: 8 of 8 lines right each; the untrusted certificate and "without https"
  are both no (the probe gives no reason for a no). **`apple`**: all 52 methods on this Mac; their runtime types compared
  with the Blood declarations by script: 52 of 52 the same (arguments inside completion blocks not compared).
  `jobs` 5 of 5; `files` 9 of 9 (one file `a` in the Trash, as expected); **`notice` 3 of 5** ("it came: no", "it came
  again (must be no): yes": the probe looks before macOS has written; with a wait in a scratch copy right 20 of 20);
  `others` (reading) 2 of 2, Safari's extension "unknown"; `picture` turned JPEG and HEIC 12 of 12 (384 by 512,
  upright), made-up card and ID page 12 of 12, absent word 6 of 6; `qr` 4 of 4; `page` plain and with a password 2 of
  2; `account-door` 2 of 2 (`ssh-add` ended with 141 and no message; shell.md expects "refused or closed");
  `windows look` waited and was ended after 30 s; `windows look-lock` gone within 4.5 s.
  `words` beside the Swift: en_AU 31 of 32, de_DE 29, ja_JP 31, ar_SA 32: 60 days ago is "last month" in Blood and
  "2 months ago" in the Swift; the German morning hour is 09:05 in Blood, 9:05 in the Swift (two lines).
  `words-swift.swift` did not compile as written (needs `as [Double]`; diff in the report).
  Not run: `windows camera` (the camera permission for programs started from this session is "not asked yet": it would
  have put a question on the screen); `fetch` with the network off; all that needs a person.
  Blood's cache: `~/.cache/blood` 15 GB, 13 workspace entries, one of a folder that is gone (28 KB). Nothing removed.
  The Mac session's own scratch caches hold 379 entries of folders that are gone, about 66 GB (listed).

Needs the owner, new: `windows camera` started as the app itself (command in `ui/shell-mac-3.md`), the panels, Quick Look
closed by hand, `locks`, `iphone`, `remind`, the `others` commands that open programs, `fetch` with the network off,
`listing`. The bundle is in the Mac session's scratch folder `mac3/e17/`.

- **21b. The second device, as far as no person is needed**: `partner-mac.md` and `partner-mac/join.log`. The corrected step
  of `reports/net/partner-mac.md` runs: attempt 3's probe build is still there, `qr.swift` compiles as written,
  `join.txt` has its 2 paths, the partner starts under `isolate.sb`, passes `wait locked` and `axout`, and waits for
  `pair.png`. Stopped after 25 s, its folders deleted. Wrong or doubtful places: `rm -f $P/x/*` stops in zsh on an
  empty folder; `isolate.sb` allows outbound to `localhost` alone, which may refuse a dial to the Mac's LAN address
  (by reading, not tested). Steps 1 to 4 need the owner (Touch ID).

- **12. Reference pictures of the Swift app**: `ui/reference-mac.md` and `ui/reference/` (316 pictures, 46 MB: 79 states,
  light and dark, default and smallest size; `manifest.tsv`, `measures.tsv`, `frames/` with every element's frame,
  `tools/`). A test build of the Swift screens, rebuilt in scratch under `org.vulti.blood.refshots` (the earlier probe
  build could not send keys, size the window or report frames; a few ways to open sheets were added; "software key" at
  the top right belongs to the test build). Of the nine states wanted first, 8 are pictured; Add device is not (in the
  test build the pairing code appears at once). Every kept picture was looked at: no password, pairing code, key
  picture or QR code; two kinds that showed something secret were deleted before the report folder. `login-code*`
  shows an expired one-time code of a public example key; `health*` shows a scratch path.
  **Two assumptions are wrong: the Mac app has no side bar (one column), and its list is a grouped `Form`, not a
  `List`.** Measures in points: window with a vault open 900 by 652, smallest 460 by 652 (locked or setup 460 by 632);
  side inset 98 (20 at the smallest); column 704 (420); rows 51 with two lines, 36 with one, a 1-point line between;
  section header text 16 with 30 above and 10 below, 10 between boxes without a header; toolbar 52; sheets 470 wide
  with 20 inset (Settings 470 by 612, New Folder 470 by 245). In force: system font 13, small 11; accent and highlight
  not set; Reduce motion, Reduce transparency, Increase contrast off; display 1728 by 1117 at 2x. The Mac went from
  dark to light by itself during the run (automatic); the dark pictures were retaken with the look set in the app.
  The signed app's log shows refused connections ("not one of this device's hosts") while the test build ran, also
  after its Bonjour type was changed to `_vbtesta._tcp` (64 lines kept); who connected is not known.
- **28. Keys in the Swift app's list**: same report, `reference/keys/` (19 pictures). Up, Down, Home, End, Page Up, Page
  Down, Return: no row highlighted, no scroll, nothing opens; the element under focus stays the `AXWindow`. Tab never
  reaches a row with this Mac's settings. With a row given focus as a screen reader does, it gets a blue ring
  (`AXButton`); the movement keys, Tab and Return still do nothing; **Space opens the row**. Not known: with "Keyboard
  navigation" switched on in System Settings (not changed).

Needs the owner, new: Add device's first screen (Touch ID in the real app); entry 28 again with "Keyboard navigation" on.
