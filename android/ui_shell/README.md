# Vulti's Android app with Blood's screens on Blood's core

EXPERIMENT, for test vaults alone: nothing ships, no cryptographer has read any of it. What is there and what is missing: `reports/android/ui-plan.md`.

Run `sh checks/phone-dates/test.sh` from the repository root with Blood
0.0.25. It checks both phone entry points with a stand-in formatter. On a
test phone, open a generated entry and a backup with timestamps near local
midnight. Background the app, change the time zone and return. Check the
day, last use and backup time against the system calendar. The original
timestamps must stay unchanged.

| | |
|---|---|
| `entry.blood` | in the place of `blood/ui_app/main.blood`: the four functions the toolkit's View calls |
| `phone.blood`, `phone.c` | the phone's side of the app's services `Keys` and `Host`, and the way to Java |
| `sheet.blood`, `passkeys.blood`, `sheet_host.blood` | what Vulti shows over another app: AutoFill's search and questions, a page that was shared; and passkeys for browsers. Its rules are `app.fill`'s and the released app's; mostly nothing is drawn |
| `java/` | `Main`, the app's Activity; `Fill` and `Form`, AutoFill's service and what a form is; `Passkeys`, Credential Manager's service; `FillActivity`, `PasskeyActivity` and `ShareActivity`, over other apps; `Phone`, what Blood asks for; `DeviceKeys`, Android's keystore; `Reminder`. All else that is Java is the toolkit's |
| `watch_out.blood`, `java/…/Wrist.java` | the phone's side of its watch: when the link is looked for, what the shared engine (`blood/watch_phone`, `blood/ui_app/core/watch_host.blood`) wants done, and the Bluetooth of it: a socket to a paired watch, the nearby check's token, and the call to a closed watch app. `tests/wrist.sh` runs it over pipes, `tests/wrist.sh --broken` with faults in it. [What was seen](../../reports/production/watch-phone-android.md) |
| `workspace.sh`, `package.blood` | `blood/ui_app`'s workspace, made one Android library |
| `apk.sh` | the library as a test app, without Gradle |
| `res/`, `symbols.py` | the screens' symbols as Android drawables, and what made them |
| `uname.c` | a workaround for emulators translating arm64, included only with `EMULATOR=1` |
| `tests/` | what of it runs on Linux, and `broken.sh`, which shows that the tests can fail |
| `emulator/` | for such an emulator alone, never in an app |

```sh
export BLOOD_SRC=<vultisig/blood at vulti/cloud-android-0.0.25> BLOOD_STD_STORE=<its std> ANDROID_HOME=... ANDROID_NDK_HOME=...
android/ui_shell/workspace.sh $W                      # EMULATOR=1 for an x86-64 emulator; UI_TREE=1 for the toolkit as it lies in BLOOD_SRC
(cd $W && blood build app --emit cdylib --target android-arm64 -o libapp.so)
android/ui_shell/emulator/f16.py libapp.so libemu.so  # for the emulator alone
WORDS=<vulti>/i18n/words android/ui_shell/apk.sh libapp.so vulti-blood.apk
```

Use the same exported toolkit settings for assembly and packaging. Set `EMULATOR=1` for both assembly and the workspace test only when targeting a translating emulator. With the patched Blood 0.0.25 on PATH, both select Android commit `70cbb1b1` by default. Blood 0.0.23 and hosts without a compiler retain `ee1454ea`. When staging Java separately without the compiler, export the same `UI_REV` used during assembly. `VB_BLOOD` alone does not identify the installed compiler. For another Android-capable commit, export its full hash as `UI_REV` and use the matching compiler and std store. For local edits, `UI_TREE=1` takes precedence. It uses the checkout's `pkg/ui`, including Java, with dependencies from that checkout's HEAD.

### Check the Android workspace on Linux

See [Linux SDK checks](../../reports/android/linux-sdk.md) for the unsigned
Java, DEX, resource and arm64 native host checks, measured sizes and tool versions.

With `ANDROID_HOME` set to SDK 36, run
`sh android/ui_shell/tests/sdk.sh "$W" [scratch-parent]` on an assembled
workspace. BloodView looks up symbols by name at runtime. This check
reads the linked drawable table and compares every compiled vector path
with the checked-in XML. It uses the names from `symbols.py` without
reading any Kotlin files. Run
`python3 android/ui_shell/tests/symbols-negative.py` to verify that
a missing, empty or substituted symbol fails the check after linking.

The Android network-change callback owns both ends of its pipe.
Blood borrows the reader until the road closes, then returns the
subscription to Android. Startup failure also returns it. A fresh
serial distinguishes two subscriptions that reuse the same descriptor.
`sh android/ui_shell/tests/changes.sh [scratch-parent]` records delivery,
failed registration, descriptor reuse and shutdown during a write.
It uses no sockets or live network. On a device, still check repeated
rotation, stop and restart across Wi-Fi and cellular handoffs, and
verify the process descriptor and callback counts return to baseline
after the road closes.

Run `sh android/ui_shell/tests/awake.sh [scratch-parent]` with a JDK
and Blood. Check a setup screen on a device with a short display
timeout. Rotate, switch away, then return. The window flag should
clear on stop and reapply only to a visible screen that needs it.
Returning to an idle list should release it. This flag does not
change the vault lock timer.

Run `sh android/ui_shell/tests/feedback.sh` with a JDK and Blood.
On a test phone, open a menu by touch, copy synthetic text, open a
delete confirmation and trigger a form validation error. Check feedback
with system touch vibration enabled and disabled, and after switching
away before a queued effect runs. Blood sends only a cue number to
Android's View. Authentication results are excluded.

On the unlocked list, Ctrl-F or Meta-F should focus Search when the
hardware shortcut is free. Check that a focused editor, sheet, scanner
or open menu keeps its input. Holding the shortcut must not repeat it.
Run `sh android/ui_shell/tests/launch.sh` for the recording Android host
and `sh android/ui_shell/tests/back.sh "$W"` for Blood routing and Back.
On the locked home screen, Back should dismiss an active Get panel
before Android takes over.
In Files, enter two synthetic nested folders and filter the list.
Back should close the keyboard, clear the filter, climb one folder at a
time and return to Android at the root. A menu, page or dialog must
dismiss without moving the list behind it.

With a hardware keyboard, focus a list row and try Home, End, Page Up
and Page Down. Press Shift+F10 to open that row’s menu. Holding the keys
must open it only once. Check that plain F10, extra modifiers, an open
sheet, an editor and a finger still on the list cannot open it. Try a
button without a menu too. The Blood host uses the same row action as
long press without publishing a reader tree.
The first enabled choice should take keyboard focus. Use Up and Down
to cycle through the enabled choices, skipping headings and disabled
destinations. Home and End jump to the first and last. Dismiss the menu
with Back and check that focus returns to the row. A renamed destination
or a replacement entry must not receive the old choice. Run
`sh android/ui_shell/tests/focus.sh "$W"` for the key and focus checks.
Verify that a focused native editor retains the navigation keys
and the system Home key still belongs to Android. The host check in
`sh "$BLOOD_SRC/pkg/ui/android/tests/navigation.sh"` uses a JDK only.

Open a site with two synthetic Accounts rows. Hold a row, then repeat
with Shift+F10. Check that Back dismisses the menu before leaving the
page, and that keyboard focus returns to that account. Start a hold and
switch pages before it fires. The old menu and any queued choice must
stay dismissed, even if the same entry is visible on both pages. Verify
that Ctrl+F continues to work only on the main list.

In Files, focus a folder and use Up and Down to move between folders and
files. Page Up and Page Down move within the displayed page. Home and End
focus its first and last available rows. Press Enter on a folder, then
activate the parent folder button and check that focus returns to the
original folder. With more than 500 rows, press Enter on Next. Focus should
stay on the new top pager and switch to Back at the end. A tap on Next
should not move keyboard focus to Back. Repeat while a sheet is open and
check that the covered rows stay still.

In a regular Blood text field, place the cursor before the middle
letter of `aéb`. One press of physical forward Delete should leave
`ab`. Releasing the key, switching focus or pressing Delete at the
end of the text must leave it unchanged. Repeat while the keyboard
is composing a letter and check that Android keeps control of the edit.

The phone's text size scales the app's whole window (`text-size.patch`);
no screen has sizes of its own for it. On Android the AutoFill row in
Settings and the adjacent Help button each keep at least 48 dp of
height. The Docs, Privacy, Terms and topic links also wrap. Offline, Try again and Open in browser
stay within the page margins. On a test device, switch text sizes while
pressing a row and check that the old press is cancelled. In the new
layout each row should open its own destination. The headless cases are
in `blood/ui_app/tests/settings_text_tests.blood`.

Inside Docs, Privacy and Terms, a link has a single name and destination
even when its caption wraps. Its target is at least 48 dp in both
directions. Table headings move above their values when two columns
would leave less than 48 dp for a link.
Check adjacent links on a phone in split view, including long unbroken
words. On an assembled Android workspace `$W` with synthetic data, run
`(cd "$W" && blood test app -k "Android Docs")` for the Android cases in
`blood/ui_app/tests/help_link_tests.blood`. The Scene checks cover layout,
names and taps. They do not verify a device screen reader.

Android reports disabled animations when the view attaches or regains focus.
The app and AutoFill sheet then snap to their final positions, including
fades and scrolling. Re-enabling animations restores the toolkit defaults.
With Blood 0.0.25 and a workspace `$W` assembled using Android toolkit
`70cbb1b1`, run `sh android/ui_shell/tests/motion.sh "$W" [scratch-parent]`
to check both headless surfaces on Linux. The phone test sends a fresh
tap to the old Settings target after a cutout change and before redraw.
It also checks that keyboard focus survives reflow and a synthetic
accessibility press works again after the new frame. A separate sheet
case checks size, insets and text changes. Presses wait for the new
frame while focus changes and Back still pass through. On a test phone,
try tapping as the keyboard opens, while rotating and on return from the
background. Only the current visible targets should respond.
Run `sh android/ui_shell/tests/frame.sh "$W" [scratch-parent]` with a
JDK to check display requests for the home illustration, Help playback
and focus transitions. On a test phone, confirm the illustration moves
while visible, pauses in the background and respects disabled animation.
The last Help or transition frame should leave an idle screen at rest.

On an unlocked card or ID form, Take Photo appears while a slot is
free. It opens the in-app Camera2 preview. The explicit shutter adds
one photo to the unsaved form. Camera and gallery photos use the same
offline reader. Review the suggested fields before saving. Enter the
CVV manually. The form, opening, slot and request must still match
when the camera, JPEG, decoded pixels and worker result arrive.
A hidden Activity loses its pending capture. These screens are the
shared ones, and `blood/ui_app/tests/still_tests.blood` checks them.

On a device, test with a synthetic ID only.
Cancel at permission and at preview, rotate, switch away during a
capture, then reopen the same form. Confirm that a late result never
fills the new form, a fourth photo hides Take Photo, and removing the
photo during a pending read prevents a late update.

Scan ID uses the Android decoder to orient the selected photo and limit
its longer edge to 3200 pixels. A vault worker searches it for a PDF417
licence barcode with the Blood ZXing reader. The shared form checks the
scan turn again before accepting the result. It tries the barcode,
then machine-readable ID or passport lines, then printed text. Scan Card
uses the same English OCR models and checks the card number with Luhn.

Scan PDF on the unlocked Add menu accepts camera or gallery pages.
The searchable option reads the edited JPEGs on Next, one at a time.
Unrecognized pages retain their images. The invisible text travels
with the PDF, including when exported. Turn the option off for an
image-only copy. OCR text is not added to vault notes or a search index.

The first Android text recognition request offers Download OCR Model.
Approval fetches 11.5 MB from a pinned GitHub commit. The app checks
lengths and SHA-256 before installing into private storage excluded from
backup. One installation serves PDFs, cards, IDs and passports offline.
Declining leaves image-only PDFs, manual entry and barcode reads available.
No model files are in the APK. Run tests/ocr-models.sh to exercise the cache.

Edit pages preserves untouched scan images and OCR text. Imported PDFs
save as new image-based copies. Document date optionally sets CreationDate
in UTC. It does not change vault history or the export filename.

On a shared file found from locked Get, Android offers Save… through the
system document picker. The in-app viewer requires an open library and
the Android host has no Quick Look provider. Check that Save… stays
disabled until the file is local, cancellation is silent, and a stale
Open command cannot start a preview.

Open on the file detail page keeps previews inside the app. Text uses
a read-only secret field. Back and Next move through long text in
slices of up to 32 KiB of UTF-8, with a new scroll position and page
number. A leading byte order mark selects UTF-16LE or UTF-16BE. Without
a UTF-16 mark the viewer expects UTF-8. Only the leading mark is skipped.
A page of UTF-16 uses up to 10,922 source units so its UTF-8 rendering
fits the same cap. Page offsets count original file bytes, and a CRLF
or a surrogate pair moves together to the next page when necessary.
The Done button keeps a touch target at least 48 dp high.
Each turn clears the old field before requesting the same file
from the worker. No temporary file or extra text cache is needed.
Images and individual PDF pages use the in-memory decoder with a 2048
pixel limit on the longer edge. Back and Next move between PDF pages.
Blood checks the file and request before using the page count or
pixels. If a later text slice or PDF page cannot be shown, Back requests
the previous page again. It stays unavailable during a pending turn.
After an image or PDF page fails, Try again requests that same page
with a fresh identifier. It is unavailable during a read, decode or upload.
Turning a page releases the previous image and resets zoom.
On a PDF at its original scale, Left and Page Up follow Back. Right
and Page Down follow Next. Keyboard Home and End jump to the first and
last pages once the page count is known. Android's system Home button
keeps its usual behavior. These keys leave text previews, active editors
and zoomed images alone.
A key already bound by the last frame also checks the current zoom before
turning the page. On device, check both ends of a multipage PDF and try
the keys while the page loads, immediately after zooming and with an
alert open. The visible Back and Next buttons still work while zoomed.
A two-finger pinch zooms the existing image
up to 6×. Drag with both fingers to pan and pinch back to fit. The
image stays clipped to its original frame. Other formats still need
Export. Closing the sheet discards its large preview and keeps the detail
thumbnail.

Run `sh android/ui_shell/tests/preview.sh "$W" [scratch-parent]` with
the same 0.0.25 workspace to test the viewer with synthetic files and
recording workers. Run `sh android/ui_shell/tests/replies.sh [scratch-parent]`
to test binary reply validation and rendering translucent pixels over
white. Android supplies straight-alpha sRGB rows from Bitmap.getPixels.
Blood converts those rows to opaque RGBA for previews, QR codes and
licence barcode scans. With OpenJDK 17 or later, run
`sh android/ui_shell/tests/page.sh [scratch-parent]` to check descriptor
and bitmap cleanup on synthetic PDF failures and verify the ARGB bytes.
On Android, open a synthetic multi-page text file, scroll to the end
and turn a page. Check the next page starts at the top. Test Back, a
lock during a turn, reopening and image decoding separately. On the
image and PDF previews, check zoom near each edge and rotate the phone
mid-gesture. Confirm that the footer stays accessible and that a
multi-page PDF shows the correct page count and page order. Try a
synthetic text file with 32 KiB of ASCII and a final invalid UTF-8 byte.
Next should show the unavailable-preview message. Back should restore
the first page, and Done should still close the preview.

Run `sh android/ui_shell/tests/picker.sh [scratch-parent]` for the Android
chooser lifecycle. Android 13 and later use the system photo picker when
it supports the selection limit. If no Activity handles it, the same
request opens Android's image-only document picker. Permission denial
and cancellation never trigger a second request. Test Open, Save,
Photos and folder selection on Android
with cancellation, rotation and a late result after closing the form. The
shell can drop a queued export. It cannot undo a provider write in progress.

Run `sh android/ui_shell/tests/backup.sh [scratch-parent]` to simulate
Android backup replacement with stable and changing document URIs. The
Storage Access Framework has no atomic replacement. A failed rollback
can leave the last good copy under a .previous name in the chosen
folder. Verify replacement on the actual document provider with test
data before relying on this path.

Run `sh android/ui_shell/tests/streams.sh [scratch-parent]` to check the
Android import reader against synthetic short, exact-limit, oversized and
stalled input streams. The test also checks multi-photo imports. Each batch
can use up to a third of the available JVM heap for its encoded reply.
That leaves room for the source images and growing read buffers. The
picker counts empty, inaccessible or oversized images as misses and
continues with smaller selections. Verify partial imports on a phone
under memory pressure and check the reported count.

Hold an already focused Blood text field to offer Paste. Selecting it
uses the same toolkit edit path as keyboard paste. Public item fields
and plain notes drawn by the shared form use their normal typing action
after a fresh focus check. Held and masked custom values are excluded.
The Android shell discards the offer when focus, field generation,
keyboard mode, window size or lock state changes. The button stays
within the space above the keyboard.
If a translation needs an ellipsis, TalkBack keeps the full action name.

On the Scan screen, Paste reads text once when the user activates the
button. It uses the shared code parser. Choose image opens the picker
separately. A hidden or covered screen, an in-progress read and delayed
frames cannot read the clipboard through this action. Check Paste with
synthetic text and verify button order at larger text sizes on a phone.

Run
`sh android/ui_shell/tests/idle.sh [scratch-parent]` with the Android
toolkit settings to exercise the idle and Paste policies and a recording
clipboard. Check menu placement, the keyboard and TalkBack on a device.

The phone and AutoFill share on-disk preferences with the app. Neither
uses the fixture table or desktop panel responses. Run
`sh android/ui_shell/tests/stored.sh [scratch-parent]` to exercise
the shared settings, item replacement and failure behavior in temporary
directories.

Run `android/ui_shell/tests/background.sh [scratch-parent]` to check background locking with synthetic worker and app state. Pairing, sharing, sync or a pending prompt can defer locking. If the last exception clears in the background, the same event applies the usual lock or cleanup. Returning first cancels only the deferral. A Lock already queued behind a save stays queued.

Run `sh android/ui_shell/tests/focus.sh "$W" [scratch-parent]` to compare
the programmatic focus paths for wrapped phone views and the desktop with
the toolkit’s view keys. Check Search and Next in the app itself, including
when a status notice is visible.

Run `sh android/ui_shell/tests/sheet-layout.sh [scratch-parent]` to check
AutoFill geometry and scroll keys. On device, open the keyboard in split
screen and verify that long results scroll, action buttons stay reachable
and a confirmation starts at its title.

Run `sh android/ui_shell/tests/cards.sh [scratch-parent]` for split-screen card
AutoFill. It exercises the activity and request callbacks against synthetic
forms, including late answers after a timeout. On Android, verify the form
receives a selected test card only after confirmation while the test vault
is open, and receives nothing after cancellation or locking.

Run `sh android/ui_shell/tests/theme.sh [scratch-parent]` to exercise Android
night-mode changes on the main activity and the AutoFill sheet with JVM
callbacks and a recording Blood surface. On device, switch modes with a
field focused and check that focus, content and status-bar contrast persist.

Run `android/ui_shell/tests/sheet-wake.sh [scratch-parent]` to check that
waiting AutoFill sheets schedule at most one wake per sheet, even during
a burst of frames. The same check covers the main view when a short poll
overtakes a long idle timer. A superseded callback must leave the next
poll intact. The Activity gives each Blood sheet a separate view ticket
before attachment. The test checks delayed wake, worker and final replies
across replacement and closure using a recording JVM handler. Rebuild the
Java host and Blood library together. On hardware, dismiss and reopen a
form during a pending reply and check that the new form remains unchanged.

Run `android/ui_shell/tests/worker.sh [scratch-parent]` with the configured Blood compiler and std store to exercise a stalled disk on Linux. The test supplies a synthetic read and a disk-free cleanup job, and checks that the worker can refuse the read while the disk is still busy. If the Blood cache is under the temporary directory, pass a separate scratch parent.

Run `sh android/ui_shell/tests/pins.sh [scratch-parent]` with both Android pins in the local toolkit clone to verify automatic selection and overrides.

Use patched Blood 0.0.25, a local toolkit clone in `BLOOD_SRC` and its matching `BLOOD_STD_STORE`. The check needs no Android SDK. It verifies every shared test source byte for byte, then runs `blood check app`. A test file keeps the desktop window type, menu builder and bundle language loader. The library uses the Android entry.

```sh
export UI_REV=70cbb1b132a2d20f90e7b4eb04027284dc8d385d
W=$(mktemp -d)
android/ui_shell/workspace.sh "$W"
android/ui_shell/tests/toolkit.sh "$W"  # compare Java sources without building an APK
android/ui_shell/tests/workspace.sh "$W"
(cd "$W" && blood test app --list -k "Android Files host")
```

The last command checks discovery of four Android-specific tests. They
exercise camera cancellation, Save eligibility, preview naming and footer sizes
using the staged app types. Listing them does not execute them. The
recording-view and camera host tests run separately so their substitute
types never enter the app library.

Run `sh android/ui_shell/tests/share.sh [scratch-parent]` to exercise
Android's share sheet with synthetic Intents. Styled text and text in
ClipData go to the Blood site picker. Shared content URIs can also arrive
in ClipData when a sender omits the stream extras. Android may supply both,
so stream extras take precedence. Verify on device with a browser and a
multi-file share, including the sender's temporary read permission.

The share check also simulates an Android file provider replying after
the share screen was closed. The worker can finish reading the batch,
but its result must be discarded without opening the app or replacing
a pending link. Verify that behavior on Android with a slow provider.

The over-app Blood sheet uses the Android text-size curve for headings,
body text, result rows and actions. At non-default action sizes, the
actions stack in the panel's scroll area. At normal size they share
the available width and wrap within each slot. Every action has a
minimum touch height of 48 dp. Text-size changes also cancel
a tap already in progress. With an assembled Android workspace `$W`, run
`sh android/ui_shell/tests/sheet-scale.sh "$W" [scratch-parent]` to check
nonlinear scaling, minimum row heights and malformed curves. On a phone,
change the system font size while picking a synthetic login or sharing
a link. Verify long translated actions fit and a held row does not fire
after the change. The app itself scales as a whole.

Files, scanner and over-app actions that must wrap use a Blood text box
with a click handler, an explicit accessible name and a button or menu
item role. The toolkit measures a button label on a single line. Keeping
the same text box when disabled preserves its wrapped height.

Run `sh android/ui_shell/tests/camera-settings.sh` with a JDK to check
the Android settings request and reply. If the system cannot open app
settings, the scanner shows an error. Dismiss it to retry without
starting a new scan.

On a narrow screen the scanner's permission notice grows with its text and the form controls stack. Check
the camera in split view with large text and a long translation. Deny
permission, confirm Open Camera Settings is fully visible after scrolling,
then close and reopen the scanner. A tap from the earlier opening must
not launch Settings. Repeat with Choose image pending and verify Cancel
still responds. The shared scene tests in
`blood/ui_app/tests/camera_notice_tests.blood` cover phone notice and
form geometry with synthetic labels.

On Android, paired sheet actions and standalone Done and Cancel controls
share the Files button sizing. They fit a 200 dp sheet and are 48 dp
high. Enter follows the existing enabled state.

In Files, the Add menu keeps File, Choose from Photos and Take Photo in the same
order while a picker or conversion is pending. Their labels still wrap
and their disabled rows reserve the same space.
Pending file operations leave the public labels visible and disable the
actions. A long translated label can wrap, while Edit, Save and Cancel
retain their full accessible names if they need an ellipsis. The preview
also stops accepting taps during an export. Delete still opens the
existing confirmation. Folder Create, Rename and Move to have the same
48 dp minimum. A stale destination tap cannot close a
reopened picker. A pending save, a removed destination and the current
folder all block the move. The row menu still moves directly. Run
`sh android/ui_shell/tests/file-actions.sh ASSEMBLED_ANDROID [scratch-parent]`
for a recording-view check. On a phone, change the system font size
during a press, check long translations and try Back while exporting.

In Files, choose **Take Photo** to open the Camera2 preview. Only pressing
the shutter requests a JPEG. The photo session has no scanner target.
The image stays in memory and goes through the same size and metadata
cleanup as a library import before the file form opens. Cancel ends the
camera and drops late images. On a phone, use a printed test pattern and check camera
permission denial, rotation, the first frame, a double tap on the shutter,
Back during capture, backgrounding, and returning to the scanner. Check
the file form's orientation and that no photo appears in shared storage.

The camera has one page for every door to it (`camera_full.blood`): the
picture fills the whole screen, under the bars too, cropped and never
stretched, and the title, the way out, the picture to choose, the shutter
and the notes lie over it. Android's view of the picture is above all that
Blood draws, so Blood tells it with the picture's place where the controls
stand, and `Eye` leaves them free. The picture fades in with its first
frame over the app's own ground, and out over the page that follows.
Without a camera, and while something is asked over it, the earlier page
with its words and buttons stands. Run
`sh android/ui_shell/tests/camera-full.sh ASSEMBLED_ANDROID [scratch-parent]`
for all eight doors at four window sizes.

Run `sh android/ui_shell/tests/camera-life.sh [scratch-parent]` to verify
that cancelled requests and permission results for a closed or replaced
screen do not open the scanner. The JVM check also covers a single
JPEG, timeouts and stale frames from the previous session. The Android host tags frames with the
64-bit open ticket. Blood keeps that ticket in the shared
camera's number and discards a decode that finishes after a replacement or
cancellation. Only a matching close can stop the current scanner.
Run `sh android/ui_shell/tests/replies.sh [scratch-parent]` for delayed
open, decode, close and cancellation checks. Rebuild the native and Java
hosts together because both the frame header and preview placement carry
the ticket. Grant permission after opening the scan page and check that
the preview appears without a resize. Open it again at the same size,
rotate the phone and check that closing the previous screen cannot hide
the new preview. The JVM check covers 64 combinations of preview size,
camera sensor orientation and display rotation. On a phone and tablet,
check that a synthetic square code stays square and upright through
quarter-turns and a half-turn with unchanged bounds. Scroll the scanner
past the top edge. The native preview should stay inside the visible part
of the Blood slot without shrinking the camera crop or hiding controls.

Run `sh android/ui_shell/tests/offline.sh [scratch-parent]` to check the
no-transport branch without filesystem or network capabilities. When a
road cannot start, local screens use the shared offline provider. A device
with a working road continues through the real Android transport.

Run `sh android/ui_shell/tests/nearby.sh [scratch-parent]` to exercise
Android discovery callbacks without a network. A lookup that completes
after loss, timeout, failure or shutdown cannot publish a stale device.
The test covers the API 31 and 34 callback styles and waits for one real
five-second timeout on each. On two test devices, disconnect one device
during discovery, reconnect it under the same name and check the list.

Run `sh android/ui_shell/tests/back.sh "$PHONE" [scratch-parent]` on a
freshly staged phone workspace. It records toolkit key and Back callbacks,
runs the Blood host policy with synthetic Settings pages and overlays,
and checks overlapping navigation and keyboard insets.

On Android 12 and later, open Search, enter test text, dismiss the
keyboard and press Back. The search should close before the app leaves.
Check that Back closes the top menu, camera or form before the page below
it, then pops one Settings page per press. Repeat with gesture navigation
and a physical keyboard. Verify that reversing the keyboard animation
during a press never activates a control that moved under the finger.

Hold a synthetic list entry for 400 ms to open its menu. Blood checks
the original control and its generation before asking for the menu.
Refresh the list during a hold. A replacement entry in the same slot
must receive neither a tap nor a menu. Redrawing the same entry should
still let the hold complete. Use `sh android/ui_shell/tests/idle.sh`
for the recording host and `sh android/ui_shell/tests/focus.sh "$PHONE"`
for the button and keyboard focus IDs. Check touch and TalkBack on a device.

Run `sh android/ui_shell/tests/idle.sh` and
`sh android/ui_shell/tests/keyboard.sh "$PHONE"` to exercise the
repeat-tap keyboard path with synthetic events. On Android, dismiss the
keyboard with Back while editing a plain note or a visible card field.
Tap the same field again. The keyboard should reopen without changing
the text. Scrolling or holding for Paste should leave the keyboard alone.
