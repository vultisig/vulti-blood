# Blood's screens on Android: what is there, what is missing

## 2026-12-30 Files and input update on patched 0.0.25

The Android phone build on 0.0.25 now pins `70cbb1b1` in
[`toolkit.sh`](../../android/ui_shell/toolkit.sh). The standalone Wear
fixture uses the same pin in its
[view workspace](../../watch/view/workspace.sh). Earlier checks used
`e988eb06` and `8b57a6ae`. All Linux fixtures use synthetic records
and recording hosts. They do not establish device or release readiness.

| Change | Evidence | Outstanding |
| --- | --- | --- |
| Hardware row menu, Android toolkit `d82335cf` | Shift+F10 sends the focused control’s existing menu action. The JVM test checks modifiers, composition, focus changes, cancelled and repeated keys. Blood Back and shortcut tests passed 9/9, gestures 23/23 and file actions 11/11. | Verify placement, scrolling, dismissal and focus on a phone with an external keyboard. |
| Files and folder search, `8b77712b` | Listings with over 500 folders or over 500 files now have Back and Next at both ends. The state check covered 36 list shapes, stale events and refresh. A 240 × 320 Blood Scene navigated three pages in both directions with 501 stand-in folders and 500 stand-in files. | Exercise long real-device lists, including touch, keyboard, row menus, rotation and search. |
| Preview recovery, `1f92f42e` and `de836475` | A failed image or PDF page can be requested again in place. The preview and Back fixtures passed 20 and 8 cases. The phone warning wrapped at 128, 240 and 310 points. Replacement, late failure, cancellation and export responses passed with a recording host. | Confirm image uploads, provider failures and interruption on devices. |
| Shared files in locked Get, `66fc261b` | Android offers Save… through the existing document picker. The file-action fixture passed 10 cases, including a blocked stale Open and disabled Save while busy or away. | In-app preview on this locked card remains unavailable. The ordinary unlocked viewer requires an open library. |
| Forward Delete, `b4f19946` | The focused Scene edited an ordinary field at a multibyte character boundary and ignored Delete at the end. SDK 36 checked the Java host, 45 form cases, 9 JNI registrations, 6 callbacks and 145 symbols. | Check a physical keyboard and composition with an Android IME. |
| Standalone Wear, `ddeaf384` | A malformed local display record now shows Ready with revision zero. Four Blood parser and lifecycle cases passed with a mock surface, plus 27 JVM checks. | Device rendering and the separate paired host remain unverified. This fixture performs no live approval. |

The shortcut uses a control ID inside the app. Neither the phone nor the
AutoFill sheet opts in to publishing a virtual reader tree. On API 34 and
later, Android marks the Blood view and its children as sensitive before
the initial snapshot. The toolkit can also mark virtual nodes and events
when a host opts in. The recording host checked the order on API 31–36.
Decision 55 still limits reader access. TalkBack on hardware remains open.

### Accounts and scrolling on December 30

On Android and iOS a 400 ms hold can open the menu on an Accounts row.
Android also accepts Shift+F10 on a focused row. Opening, choosing and
returning focus all require the original list or Accounts page. A page
switch or a covering dialog discards the old request. Ctrl+F on Android
and Cmd+F on iOS still search from the main list.

* The Android hold fixtures passed 23/23 on `d0e4cd0a`. The iOS debug
  hold and routing fixtures passed 10/10 with toolkit `b403ece4`.
* Android `be5b3f59` passed 9/9 focus and 10/10 Back and shortcut checks.
  Recording hosts also exercised the API 31, 33 and 34 Back callbacks.
* On `ab7dfd33`, six headless Blood Scene checks passed for scrolling
  rows on the visible page. Accounts and Get now keep the pan on both
  phones. Files also keeps it on iOS. The Android Files action already
  let the pan through. The tests ran on Linux with the iOS toolkit and
  exercised both phone selectors and the desktop controls.

The production Android workspace matching `3e59d465` passed the following
type check on Linux with Blood 0.0.25 and toolkit `70cbb1b1`. Run it from
the assembled workspace root. This covered Accounts, hold, keyboard and
menu dispatch before the later scrolling and heading changes.

```sh
blood check app.droid_open app.droid_event app.droid_close app.turn app.held \
  app.phone_menu_event app.phone_menu_target app.phone_menu_heard app.phone_find \
  app.App.row_owner app.on_row app.accounts app.pressed_row app.draw_menu \
  app.file_hop --all-errors
```

On devices, drag across rows in long lists, hold a row without moving
and switch pages before the hold fires. Check that only the visible
list scrolls, only a stationary hold opens the menu, and Back returns
focus to the opener while the page remains current.

For the focused phone checks use a fresh Android workspace `W` from
[the phone build instructions](../../android/ui_shell/README.md). The
[Wear checks](../../watch/wear-preview/README.md#linux-checks) use a separate
workspace. The shared UI check compares the toolkit pins for both watch
previews with their respective phones.

```sh
sh android/ui_shell/tests/preview.sh "$W"
sh android/ui_shell/tests/back.sh "$W"
sh android/ui_shell/tests/focus.sh "$W"
sh android/ui_shell/tests/idle.sh
sh android/ui_shell/tests/file-actions.sh "$W"
```

The shared app tests include
[`file_pages_tests.blood`](../../blood/ui_app/tests/file_pages_tests.blood)
and [`file_warning_tests.blood`](../../blood/ui_app/tests/file_warning_tests.blood).
The focused runs used extracted app functions and synthetic dependencies.
The complete app suite and a new packaged app build are still pending.

### Phone controls checked on Linux

The following checks used synthetic input and patched Blood 0.0.25. The
recording hosts exercised dispatch without starting a device. Focused
Scene runs used the iOS font metrics for both phone modes.

| Controls | Evidence |
| --- | --- |
| Held rows and Move to at `b86e9e4e` | Android idle and gesture tests passed 23/23. iOS host routing passed 9/9. A changed row, destination or generation cancels the held target. A redraw of the same row still accepts it. Android file actions passed 10/10, and the shared destination test passed with both message layouts. |
| Get and Help at `727106b4`, errors at `eafd901f` | A four-test Scene run covered widths 220–390, a longer Get translation and error views 120, 176 and 360 high. Scrolling the error text left OK in place. Tap, Enter and Escape each emitted a dismissal. |
| File controls at `04573109` | Two Scene tests checked wrapped labels, available and unavailable actions, corner taps and Move to at widths 128–340. |
| Android sheet actions at `5826f0f1` | Ten recording tests passed. The sheet fixture covered width 200–600 and type sizes 12–35. Single and paired controls stayed within the sheet with 48–60 dp targets. Enter followed the enabled state. |
| Detail footer at `21ed2c3f` | Three Scene tests passed, including the footer at usable widths 88, 160 and 280. With the actions side by side or stacked, a tap between the controls did nothing. |

At `b86e9e4e`, both production workspaces assembled on Linux and the
following checks passed in their respective workspaces. These checks
predate the subsequent Help, error, file and sheet changes.

```sh
# Android
blood check app.droid_event app.finger_at app.held app.turn app.pressed_row app.draw_menu app.draw_move_to

# iOS
blood check app.phone_event app.phone_input app.row_held app.turn app.pressed_row app.draw_menu app.draw_move_to
```

On a phone, retest a long press during list replacement, check text after
a font change with a sheet open, and try scrolling a long message with the
keyboard visible. Native font metrics, hardware input and screen reader
behavior still require device checks.

### Gallery and destination checks on December 30

The Android production workspace at `35d734c4` passed the seven gallery
checks below. The iOS workspace at `d0e6a30b` passed all eight of its
checks, including the actual Move to dispatch and name field. Run each
command from the corresponding assembled workspace root with Blood
0.0.25 and the matching standard library.

```sh
# Android
blood check app.draw_gallery app.gallery_pinch_hit app.gallery_pinch \
  app.gallery_panel app.gallery_frame app.gallery_image app.gallery_unavailable

# iOS
blood check app.items.on app.draw_move_to app.phone_move_allowed \
  app.phone_folder_ready app.name_field app.draw_gallery app.gallery_pinch app.gallery_pinch_hit
```

At `a986b5c4` three Scene tests confirmed the old missed tap, the
expanded phone fields and the unchanged desktop field height. The
tests covered empty and populated values and long folder captions.
At `d0e6a30b` the Android file action, photo and item camera fixtures
passed 11, 8 and 6 tests respectively. The file action fixture also
checks the shared Move to handler. A delayed tap from an older sheet
or a destination that has disappeared leaves the current sheet open.
Direct menu commands retain their existing behavior.

On a phone, check focus and editing in the folder name and file label
fields with the system keyboard open. Reopen Move to for the same item
and verify that only the current selection takes effect.

## 2026-12-29 Linux update on patched 0.0.25

The December 27 emulator observations and size figures below belong to the earlier build. This pass used phone toolkit `8b779f47`. The newer phone pin is listed above. See [the Linux SDK checks](linux-sdk.md) for unsigned component sizes, tool versions and repeatable tests. This pass used only synthetic data.

| Area | Current source and Linux evidence | Still needs verification or implementation |
| --- | --- | --- |
| Files | Blood pages through UTF-8 and marked UTF-16 in bounded slices and PDFs one page at a time. Image and PDF previews support pinch and pan. Synthetic tests exercise binary replies, stale results and cleanup. | Device rendering, large media and PDF behavior under memory pressure. |
| Files actions | Edit, Open, Export, Delete and the folder controls use Android font scaling and 48 dp minimum targets. Eight focused tests cover controls, moves, stale destinations, direct menu moves and cancellation of touches during text reflow. | On a device, check translated labels, system font changes while pressing and Back during a provider action. |
| Photo capture | The Files action and unlocked card and ID forms open an in-app Camera2 preview. The shutter requests one JPEG. Synthetic callbacks cover cancellation and Activity replacement. | Check live permission changes, rotation, interruption, low light and release of the camera. |
| Share and save | Accept Android stream extras or ClipData, including styled text. Cancelled shares discard late data. Photo selection uses the available heap to bound replies. JVM tests cover these limits, overlapping expiry and reads, picker tickets and backup replacement. | Real provider grants, interruption and recovery. A third-party provider may leave temporary documents after a failed rename. |
| Forms | Card AutoFill restores the original form and checks the owner, request and response. The Blood sheet scrolls within the remaining space and consumes Android's font-size curve. | Device split screen, translated actions, keyboard, TalkBack and physical screen capture. Some main vault screens still use fixed text sizes. |
| Touch and appearance | Hold to paste into focused toolkit fields and eligible unmasked custom fields. Paste fits above the keyboard. Changed insets cancel a held tap. Main and sheet react to theme and animation settings. | Device keyboard and clipboard behavior, live changes and visual comparison. |
| Accessibility | For an enabled row with a menu action, the toolkit can now pass TalkBack long-click to Blood. A focused Blood routing test and synthetic Java callbacks passed. | The phone does not publish a reader tree. Decision 55 still applies. Check TalkBack on hardware before claiming access. |
| Reminders | On Android 13+, Blood records the one-time request only after the current Activity dispatches it. `android/ui_shell/tests/notify.sh` covers 22 synthetic dispatch cases, including a replaced Activity, failed post, cancellation and a pending camera request. | On device, check notification allow and deny, restart, and delivery at the next eligible local 10:00. A dispatch failure leaves the marker unset for a later launch. |
| Scanner | Selected and captured ID images go to the Blood licence barcode decoder. Cards require manual input. The scanner reads clipboard text only on an explicit Paste tap. The Android camera host rejects stale permission results and frames. | Camera hardware, rotation, permissions and low light. No card or ID OCR runtime or models were packaged. |
| Wear | An isolated [Wear preview](../../watch/wear-preview/README.md) uses the Blood presentation with synthetic inputs. The SDK host checks and arm64 API 28 fixture link pass. | Live pairing and authorization, wrist and proximity checks, device rendering and timing. The pinned compiler does not list `android-armv7`. |

The phone still needs Android framework bindings. The app has twelve Java source files and one JNI bridge. The toolkit supplies four Java sources and five C host units. These counts exclude Android framework APIs and compiler runtime code. The standalone Wear preview has its own Activity and the shared toolkit host. It does not exercise the paired Kotlin watch package.

### Settings, Help and sheet input

On the Android sources at `ab79a548`, patched Blood 0.0.25 passed
`blood check app.droid_open app.droid_event app.turn app.system.heard app.items.on app.scan_still`.
This check predates the following layout changes.

At `73f9cb39` and `33d8759a`, eight focused tests passed with the
`8b779f47` toolkit, the app's tap-origin patch and synthetic content.
Settings, About, Docs topics and offline recovery controls were tested
at 260, 320 and 390 dp, with small, default and large text. The tests
check wrapped German labels, separate Help and Settings targets,
48 dp minimum Android button heights and unchanged iOS and macOS
control sizes. The sheet rejects presses at old coordinates after a
change to insets, text size or surface size. Tests confirmed that
focus and Back can still pass while waiting for a new frame.

Use `sh android/ui_shell/tests/motion.sh "$W" [scratch-parent]` for the
sheet check with an assembled workspace. The app tests are in
`blood/ui_app/tests/settings_text_tests.blood` and
`blood/ui_app/tests/help_target_tests.blood`. Physical text shaping,
rotating while pressing, live font changes and assistive input still
need device checks. Synthetic accessibility events do not establish
reader availability.

### Paged text files

At `40b5d351`, the Android viewer and the shared file summary recognize
the same leading byte order marks. The Android viewer reads UTF-8 and
explicitly marked UTF-16. A page contains up to 32 KiB of UTF-8 before
the continuation indicator. Source offsets count the original bytes.
The selected UTF-16 slice contains at most 10,922 code units, so even
three-byte UTF-8 characters fit. A surrogate pair or CRLF stays together.

Run `sh android/ui_shell/tests/preview.sh "$W" [scratch-parent]` with
the assembled phone workspace. All 18 tests executed on Linux using the
toolkit's secret text field and synthetic worker replies. Five shared
summary tests passed without Android dependencies. A separate local
fixture compared whole-file decoding with concatenated page contents
in 40 boundary cases covering both byte orders. Check scroll position,
Back, Next and the displayed line breaks with synthetic files on a
device, including while rotating and after leaving the viewer.

### Files controls and camera settings

At `8bee8e19`, a targeted `blood check` passed for 18 functions in the
assembled Android app. It included the scanner, camera, file preview,
menus and the exhaustive sheet crawler. The crawler distinguishes the
Android preview from the file form. Assembly verification accepts only
that one extra match arm in the shared tests. A missing, changed,
duplicate or wildcard arm and an unrelated test change were rejected.
The four Android-specific tests also passed with a synthetic host.

At `af77c730`, run `sh android/ui_shell/tests/file-actions.sh "$W"`
against a matching Android workspace to repeat the recording-view tests.
They exercise the staged move dispatch and use only synthetic entries.

The focused scene at `1c80ea61` exercised edge taps on Passwords and
Files with a 24-point track. Targets measured at least 48 dp on Android
and 44 pt on iOS. A separate sweep covered 64 phone layouts. On devices
check split view, translated labels and the Back arrow in a folder.

At `c184f3b3`, the camera Settings shortcut carries the opening number
through the message and deferred work. Two focused synthetic tests
covered the pre-vault scanners, stale turns, a covered or hidden
window and an unavailable permission shortcut. Android uses its
application details page, iOS the app settings URL, macOS the camera
privacy pane and Windows the webcam privacy URI. Linux has no camera
settings command. Device checks still need to cover denial, settings
launch and returning to the same scanner after granting permission.

At `490e74ac`, two focused tests exercised 50 synthetic layouts with
the pinned toolkit's real scene and outline text. The camera notice
grew to fit translated text. The Settings action responded to picks
at both corners. An unavailable Choose image retained its height and
had no control. The form kept its Cancel or Done button active.
The Android over-app sheet and Files menu use the same wrapping text
control because a toolkit button measures its caption on one line.

The Java fixtures exercised a repeat keyboard request, six stale or
unnecessary requests and 64 camera preview orientations. They also
checked permission callbacks, Activity replacement, cancellation and
single-shot JPEG delivery. These tests used no physical camera.

On both phone platforms, try the scanner in a narrow split view and
at larger text sizes. Verify that a denial leaves the settings action
within scroll reach. Return to the same form, start choosing a picture,
then cancel while the choice is pending. On Android also hold a finger
on a scanner action and change text size. Releasing must not activate
the action at its new location.

### Card and ID camera actions

Six synthetic Blood tests exercise the assembled capture functions.
They change the sheet, form, slot, visibility, active task or alert
between request and delivery. Duplicate shutters, cancellation, a reused
ticket, invalid image sizes, removed photos and out-of-order reads are
covered. The eight Files camera tests and five Back tests passed with
the same camera changes. The Back host recording also passed the API
31, 33 and 34 paths. No camera or real identity document was used.

The new Android path adds no library, model, permission or external
camera app. A successful shutter attaches to the unsaved form through
the ordinary photo path. The PDF417 read is optional. It cannot read
printed text on the front of a card or an ID.

### Compact phone controls on Blood 0.0.25

The focused Linux fixtures use the pinned toolkit’s real Scene and
OutlineText, a synthetic model, placeholder graphics and no credentials.
Tests check both corners of the transparent targets while keeping the
original glyph sizes. The phone actions use 48 dp on Android and 44 pt
on iOS. Tests also select the macOS, Windows and Linux layouts and
check their original dimensions.

- `detail_target_tests.blood` covers Copy, Reveal and the two word
  count buttons. `code_target_tests.blood` checks the countdown, value
  and Copy target together, including a 240-wide phone.
- `switch_target_tests.blood` checks long wrapped names on ordinary
  switches. `fixed_switch_tests.blood` checks the full accessible name
  on a single-line share row with a precomputed height.
- `photo_target_tests.blood` exercises empty, one-tile and four-tile
  groups. It checks both corners, long names and Remove buttons across
  the two-column wrap at 222 dp on Android and 206 pt on iOS.
- `picker_target_tests.blood` checks adjacent rows, their full accessible
  labels, the pop-up role and the reserved space for the arrow.
- `gallery_target_tests.blood` checks the image bounds, single-photo
  layout, multi-photo navigation and disabled endpoints. A 216-wide
  sheet and a 104-high landscape sheet exercise the compact cases.

A separate assembled Android check passed all 17 functions below,
including the picker, multiline switch and gallery callers. After
assembling with the phone toolkit pin, run in the workspace root.

```sh
blood check app.copy_row app.lines_row app.word_count_row app.code_row \
  app.code_layout app.toggle app.switch_row app.photo_tiles app.photo_row \
  app.photo_form app.draw_gallery app.gallery_frame app.pop_up \
  app.label_rows app.field_line app.factor_rows app.draw_detail
```

On physical Android and iOS phones, check translated text and the
largest system text settings with a touch inside each corner. Check
a narrow split view, then rotate in a four-photo gallery. Confirm a
single photo uses the space left by the arrows and a tap beside a
picker stays in its own row. Scene accessibility checks inspect the
internal action names only. Decision 55 still applies.

### Gallery changes during a refresh

The shared phone gallery now associates a pinch with the uploaded
image displayed in that slot. An ordinary redraw preserves the gesture.
A different image starts at its original scale after it appears. If the
slot disappears, the gallery keeps Done and shows the localized error
instead of a position or arrows.

A Linux debug run on Blood 0.0.25 passed 23 synthetic preview tests
and 3 shared layout tests. The layout cases cover missing slots with
no remaining photos or two remaining photos on all five OS layouts.
The narrow phone cases use a width of 200 dp on Android or 200 pt
on iOS. They check the Done target and accessible labels. The separate
iOS debug fixture passed all three tests with the Blood Surface and
synthetic pinch events.

On a test device, replace the visible synthetic image while pinching.
Check that the replacement stays at its original scale until a new
gesture starts. Remove the last photo while it is visible and check
that Done returns to the detail page.

## 2026-12-27 baseline

The owner: "skip kotlin-shim, go straight to blood UI + blood core on android". So: the screens of `blood/ui_app` as they are, drawn by the toolkit, calling the Blood core directly, in `android/ui_shell`. No UniFFI, no Kotlin core. An EXPERIMENT for test vaults; nothing ships, no cryptographer has read the ports, nothing has run on a phone.

## Shown by building, not by reading

- **All of `blood/ui_app` builds for `android-arm64`**: screens, core, network, tailcat, code reader, in one library of 12.9 MB stripped, 7.1 MB compressed. Another entry stands in the place of the desktop's window loop (`entry.blood`), and `phone.blood`, the sheet over other apps (`sheet.blood`) and the Java are all that is Android's own beside the toolkit.
- **Seen on the emulator** (27 December). From a fresh install: the first-run help, home, the choice of a setup, a vault's name and a passphrase typed on Android's keyboard into secret fields, the eye, Back, and the emergency code made by the core. Then, with a test vault of 200 logins that the app's own scripts had made on Linux: the locked home, unlocking with the emergency code, the list, scrolling it, a login's page.
- The library opens the app, takes a size and steps frames on arm64 with Android 12's C library under qemu, without a trap.

## What the toolkit has for Android (upstream's, the same in `vulti/ui-all`)

`BloodView`: a `SurfaceView` with a render thread; Vulkan 1.1 renderer; touch, fling as Android's own, pinch; bars, cutout and keyboard insets frame by frame; predictive Back; TalkBack; text sizes; high refresh rates; fonts from the APK; reduced motion. Upstream's `dev` has nothing more for Android today; two of its branches (`fix/ui-android-*`) mend a spin and a rejected keyboard.

## What was missing and is written (branch `vulti/ui-android` of vultisig/blood, from a350b25c)

| | |
|---|---|
| `blood_ui_field_offsets` | the one function without which a secret field does not link. Answers 0, as on Linux: the toolkit then lays the text out itself |
| **Typing into Blood's own fields** | upstream lays Android's `EditText` over a field, which keeps the password as a Java `String` that nobody can wipe. Now the View itself is what the keyboard writes to: each piece goes on as it comes, nothing is kept in Java. A secret field says "password, learn nothing" |
| `Surface.send_with` | a message from outside the tree: jobs, the clock, the size |
| `View.within` | the room that bars and keyboard leave, for a screen that asks for the window's size |
| Symbols | upstream draws Apple's symbol names as a letter or a dot. Now a name is looked up among the app's drawables; the shapes are those of today's app (`symbols.py`), 112 of them |
| A revealed secret | was asterisks. Now it is put into the frame's text for one present and wiped, as in the toolkit's desktop window |
| `setInitialSnapshot` | where the app's files are and its language, before the first frame |

## Against the released app (`android/` at 3f6bfc16)

**On Android** says what was seen on the emulator, not what a test elsewhere says. "In the library": the screens and the core of it are `blood/ui_app`'s, tested on Linux by their own session, and nobody has opened them on Android yet.

| The released app | Blood on Android |
|---|---|
| **Keys and unlocking** | |
| Identity, its ML-DSA seed, quick key in the keystore (`Keys.kt`) | **built**: the same aliases, parameters and rules (`DeviceKeys.java`); made on the emulator. Not yet: the second agreement key, for the vault slots in StrongBox (`SlotKey`) |
| Fingerprint, face or the phone's lock (`Biometrics.kt`) | **built**; seen with a PIN. A finger and a face: phone |
| First run, setup choice, name, passphrase, emergency code | **seen** |
| Picture key: drawn pictures, or a picture of one's own | in part: both begin on the emulator |
| Open with code, picture, another device | code **seen**, chosen as a file and read by Blood's port of ZXing; the picture and another device: built |
| Scan with the camera | **built**: Camera2, its picture **seen** in the scanner's screen, its frames read by `pkg_zxing`. A real code before a real camera: phone |
| Locks when left, after 15 minutes, not in the middle of a pair | built; that a pair goes on when the app is left **seen** |
| **The vault** | |
| List of 200, scrolling, a login's page | **seen** |
| Search, sorts, kinds, folders, add, edit, retire, delete, passwords made, one-time codes, passkeys kept, SSH, notes, cards, IDs, Wi-Fi, health, recent, decoy, activity | in the library |
| Copy: hidden from previews, gone after 60 s | **built** (toolkit) |
| Files, photos, folder for backups, save as, share a code, open a site | built, on Android's own pickers; "save as" **seen** |
| Previews of files, PDF | PDF's first page: built. A file shown large: not begun |
| Breach check, help pages from the web | built, not run: no outside server is asked from here |
| Reading a card or an ID by camera (PaddleOCR on ONNX Runtime), licence barcode | not begun; the readers are being ported (`reports/packages`) |
| Reminder at 10:00 for saves that wait | built, not seen |
| Its ten other languages | built (the words are packed into the app), not seen |
| **Other devices** | |
| Nearby (NSD, TCP) | **seen**: two apps on one emulator found each other by Android's own discovery, and the second joined the first's vault of 200 logins, to the end on both, one of them with real keystore keys |
| Tailcat and its relays | built, never run here: a test reaches no public relay |
| Unlocking with another device, sync, sharing, bots | the same road, built; not seen |
| iroh | goes (decision 58) |
| **What Android starts by itself** | |
| AutoFill in browsers | **seen**, with a form that tells Android what a browser tells it (the emulator's WebView does not run): "Vulti: Get login9.example", one check, and the logins are in the list under the field, with nothing of Vulti's drawn between. A page by http gets nothing. A real browser: phone |
| AutoFill in apps, by the site's own word (`AppLinks.kt`) | **seen**: the first search by the app's name, the login picked, the site asked, "Fill in …?" as no site could be reached here, both fields filled. The site's file, another signer, links kept and used again: tested on Linux |
| Codes: one field, a row of boxes, half a code that another device completes | tested on Linux, not seen. The ask for the other half goes out only while Vulti runs: the released app sends it from the background |
| Save from a form | **seen**: Android asks, and the app's own form opens with the site, the name and the password |
| Share sheet: Get or a new login for a page; files, "Open with" | **seen**: a login to copy from, the form with the page's address, one file into its form, two kept for the next unlock. The files stay in memory |
| `otpauth:` links | **seen**, waiting for the unlock. `vulti.org/c` links: built, not seen |
| Cards into a form (`CardFill.kt`) | built, not seen: only while a vault is open beside the page, in split screen, as in the released app. Which field gets what is tested on the JVM |
| Passkeys for browsers (Credential Manager, Android 14) | **seen** on an Android 14 emulator, with an app that asks as a browser does: made, listed, signed in with, and the signature found good by OpenSSL. Another site's page, a page by http and an app that is no listed browser are offered nothing. Without AndroidX: its formats alone. A real browser: phone |
| The watch (Wear OS), and it helping to unlock over Bluetooth | not begun here |
| Widgets | the released app has none |

**The look, and decision 61:** the look is the Blood Mac app's, on every platform; here only the phone's layout and Android's manners are its own. `android/ui_shell/phone.patch` was made toward the released Android app's look, further than that decision allows. To be sorted:

| Stays: layout for a phone, and manners | Goes when the Mac's look lands |
|---|---|
| Forms as full pages, no sheets; pages without room for the Mac's window buttons; rows and signs a finger can hit; menus where the finger was, a held row's menu; switches to press by the whole row; Back | Material's type sizes and colours, outlined fields with their names on the edge, 28-round questions, 52 by 32 switches, rounds with letters, the +, the order of sections, the note's bar |

**Android's own ways, seen on the Android 14 emulator:** a row held for 0.4 s opens its menu; a label is changed on the login's page and saved at once, one of a person's own words too; Back closes a menu, a question, a form, a page; Settings' AutoFill row opens Android's page; a card typed in and saved; a note written, kept over a lock. The app has its icon. Not seen: a file's page, a folder made and its menu, sharing, backup, joining in this patch.

**Mended:** plain fields that the screens draw themselves (a card's bank, its expiry, notes) took the keys and opened no keyboard, so what was typed was lost. A swipe that begins on a field no longer opens the keyboard.

**Only a real phone shows:** speed against the released app, smoothness, finger and face, StrongBox and TEE, the camera, other keyboards, TalkBack by ear, and what a phone does to an app in the background.

## Missing in the toolkit

| | |
|---|---|
| **A revealed secret in the renderer's caches** | the text atlas and the table of widths keep each character that was shown, not their order; the copy of a frame's text is freed unwiped. `UI_RUN_SECRET` is honoured on the Mac, not on Android. Before any real vault |
| Paste by holding a finger on a field | today by the keyboard's own paste alone |

## Next, from Wednesday 30 December

1. The secure session's review of `vulti/ui-android` at 32b743bd, before any real vault: wipe the frame's text in the renderer; no key and no pixels kept for a secret run; a late piece of typing must not reach another field; restart the keyboard per field, not per kind; no composition in a secret field; wipe the byte arrays; `FLAG_SECURE` (the shell sets it where the app is not debuggable; the toolkit's examples do not). Also its eighth, a keyboard that deletes without end hangs the view, and two searches of memory and of the saved state. None of it is done.
2. The toolkit branch: ui-all is merged in at e83a66ea and Android's own tests pass; the whole suite has not been run on it. Then it can be merged.
3. Decision 61: the table above; one switch "this is a phone" together with iOS.
4. Decision 63: nothing left at a crash (`reports/crash/switch-off.md`), measured with a marked secret.
5. Decision 67: open what the released app 26.7 to 26.9 stored, under its own names; an upgrade test on the emulator.
6. `pkg_ocr` for arm64: size, and the app's sample card on the emulator. Then "Scan card" and "Scan ID".
7. Cards into a form in split screen, `vulti.org/c` links, a second agreement key in StrongBox, the ask for half a code in the background, paste by holding a finger, a large preview of files, accessibility, the watch.
8. A phone, for speed and the rest that no emulator shows.

## Tests of Android's own part

`android/ui_shell/tests/test.sh`, on Linux: the sheet over other apps on `blood/ui_app`'s test vault, with the released app's own cases for which app may have which site's logins and what a page may ask of a passkey, 10 tests; and the rules of forms on the JVM, 45 checks. `broken.sh` spoils 16 rules one by one, and all 16 are seen.

## Faults found on the way

- Blood's `std` asks the running kernel, not the target, how `struct stat` is laid out. On an x86-64 emulator that translates arm64 every file then reads as no file. A phone is not affected. Told to the fork's session; `uname.c` stands in.

- **Mine, mended:** letters typed quickly were lost (`te` of `test phrase nine lamps`), because the entry sent the app a message between two keystrokes, which made the tree stale. Such messages now go in only right before a frame; the toolkit has a test for it.

## Downloaded for it

Android 14's emulator image, `x86_64-34_r04.zip` from dl.google.com, SHA-256 b57f6386…9cb2b3 (its SHA-1 is Google's own); and AndroidX's `credentials-1.6.0.aar`, which the released app uses, SHA-256 90519225…c3cf227, only to read its formats: none of it is in the app.

## How it is run here

There is no phone and no hardware virtualisation, so: Android 12's x86-64 emulator in software, which translates the arm64 library. Its CPU lacks one instruction the drawing needs; `emulator/f16.py` puts whole-number code in its place in the test copy alone (all 2^32 values compared with the CPU's: 0 wrong). It shows whether it works and how it looks. Since the evening the same runs natively there: `--target android-x64`, the fork's commit f981fe0f picked onto its 0.0.23. **It says nothing about speed or smoothness (decision 40): that needs a phone**, as do biometrics, the keystore's hardware, the camera, other keyboards, and TalkBack by ear.
