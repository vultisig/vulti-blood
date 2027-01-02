# Vulti's iPhone app with Blood's screens on Blood's core

EXPERIMENT, for test vaults alone: nothing ships, no cryptographer has read any of it, the device's keys lie in a file of the app's folder. What is there and what is missing: `reports/ios/ui-plan.md`.

| | |
|---|---|
| `entry.blood` | in the place of `blood/ui_app/main.blood`: what the toolkit's `BloodView` calls |
| `main.m` | the scene, the cover in the app switcher, what wakes the app |
| `workspace.sh`, `package.blood` | `blood/ui_app`'s workspace, made one iOS library. The toolkit is branch `vulti/ui-ios` of `vultisig/blood` at `PIN` |
| `build.sh` | the app without an Xcode project: the simulator's, or an unsigned one for a phone |
| `watch_out.blood`, `WatchSeam.m`, `watch/` | the phone's side of its Apple Watch over `blood/watch_phone`: the link, the two radios, the watch app in the iPhone app; its host and screens are `blood/ui_app`'s (`core/watch_host.blood`, `screens/d_watch.blood`). `reports/ios/watch-phone.md` |
| `run.sh`, `drive.m`, `scripts/` | works it in a simulator by a script, with pictures |
| `phone_walk.blood`, `entry_tests.blood` | the same scripts on any computer, without a screen |
| `time.sh`, `scripts/time.txt` | the speed table: each row from the press to its end, in the simulator, or without a screen on any computer |
| `check/text-size.sh` | the system's text size, which grows the app's whole window (`text-size.patch`): the arithmetic, and that no place misses it |
| `check/idle.sh` | counts how often the job threads wake with nothing to do |
| `check/` | reads the Objective-C on a computer without Xcode, against headers that are NOT Apple's |

```sh
export BLOOD_SRC=<vultisig/blood with vulti/ui-ios> BLOOD_STD_STORE=<std of the pinned compiler>
ios/ui_shell/workspace.sh $W && cd $W
blood test app
cd - && ios/ui_shell/check/walk.sh $W /tmp/new-folder ios/ui_shell/scripts/first.txt ios/ui_shell/scripts/again.txt      # Linux
```

`first.txt`: a fresh install, a vault with its picture key alone (two copies saved, one read back, the first backup), a login saved, the background, which locks it. `again.txt`: started again, opened with the picture, the login read.

### Testing the iOS toolkit checkout

Set `UI_REV` to a commit in `BLOOD_SRC` or use `UI_TREE` to select a working checkout. With `UI_TREE`, the checkout supplies the revision and the local copies of UI, color, GPU and motion where present. The standard library store stays that of the pinned compiler (BLOOD_COMPILER in `release/pins`), never the toolkit's.

With `BLOOD_SRC` and `BLOOD_STD_STORE` set, run `sh ios/ui_shell/check/toolkit.sh /path/to/clean-ios-checkout /new/scratch-folder` to compare the pinned and working copies and check rejection of a desktop toolkit.

Run `sh android/ui_shell/tests/worker.sh /tmp ios` from the repository root to exercise the iOS worker with a synthetic stalled read. This checks refusal of the waiting job, cleanup and recovery through the shared disk adapter. It does not test native backgrounding or termination. Thread teardown still waits for outstanding disk calls to return.

Live events open web and mail links through UIKit. Blood checks the scheme,
asks Foundation to parse the address and checks for a web host and a handler.
A successful request means UIKit received it. Completion happens later.
The headless driver records requests without opening an external app.
On a test device, check Open Site, a mail link with and without a configured
handler, and return to the app after a successful handoff.

The device host also uses the shared Foundation formatters for dates,
relative time, counts and file sizes. The local calendar determines Today
and Yesterday. Headless walks keep their deterministic values. Verify an
overnight date change and the preferred number format on a test phone.

Run `sh checks/phone-dates/test.sh` from the repository root with Blood
0.0.25. It checks both phone entry points with a stand-in formatter. On a
test phone, open a generated entry and a backup with timestamps near local
midnight. Background the app, change the time zone and return. Check the
day, last use and backup time against the system calendar. The original
timestamps must stay unchanged.

When backgrounding interrupts a pairing or sharing flow, the scene records
a deferred lock. A worker tick that finishes the flow while hidden delivers
the normal screen lock before drawing again. Returning during the flow
cancels only the deferral. The scene posts the foreground event before
removing the switcher cover.

A code of Vulti's that the phone's Camera app reads is an address,
`https://vulti.org/c#...`. iOS opens the app at it if the build has the
right to that site (`ios/lab/names.py`: only under the released name) and
the site's file names the app. main.m gives it to Blood as it gives a
setup link; `link_opened` waits a minute for what is under way, and beside
an open vault takes a share's code alone. The code gets a page of its own
(`screens/link_page.blood`); after Continue it goes as if the app had
scanned it. Join on a Wi-Fi network's page (`join_ios.blood`) needs a
right too; without it `VultiJoinsWifi` is not in Info.plist and there is
no button. Both were seen in the simulator, before that page was there;
neither on an iPhone yet.

iOS keeps the window session of an app that had this id before, with that
app's delegate in it, and brings it back at the start. `adopt` in main.m
then gives the scene ours, once, and leaves the session as it is kept. A
link that started the app is nowhere to be had in that case (no launch
options, the delegate is SwiftUI's); one that comes while it runs is not
lost. Swiped away once in the app switcher, the app gets a session of ours
for good: that swipe is a step of the install. check/window.sh runs the scene's code on Linux against a made
up UIKit, with broken copies.

The iOS scene requests a longer display timeout while a device-transfer
code screen is visible. It restores the system timeout on exit, background
or close only if it disabled that timeout itself. Verify the behavior with
Auto-Lock enabled and with a pre-existing host override on a test device.

### Image and PDF worker

The live phone host sends thumbnail, PDF first page, QR, text and PDF417
recognition, photo sanitization, PNG and JPEG requests to one Blood worker.
The pending input channel has eight slots. A full or closed queue reports
failure immediately. Leaving a screen removes its ticket. Work in progress
can finish but its discarded answer is wiped. The headless phone walk keeps
the synthetic Desk.

The worker uses the existing shell's ImageIO, Core Graphics, Vision and
PDFKit bindings. The last two are additional Apple system framework links.
The iOS workspace substitutes UIImage.CGImage for the NSImage selector and
marks the stateless runtime and image function tables shareable in the
assembled copy. A decoder invocation creates and drains its pool on the
worker. No UIKit views or pool handles travel on the queue.

Run the media queue tests with synthetic inputs. On Apple hardware, check
a rotated photo, a large thumbnail, a locked PDF, an unlocked PDF at 3x,
QR and PDF417 scans, cancel during recognition, then background and close.
Confirm the app stays responsive and does not deliver stale results.
The Photos picker, document picker, camera and share sheet are separate
host requests. This worker accepts bytes already in memory.

### System settings

The iOS host requests the app's Camera permission settings via UIKit's
published settings URL. Only the built-in action can use it. Links from
entries still accept web or mail schemes only. The AutoFill button requests
the credential-provider settings pane through AuthenticationServices,
an Apple system framework. The response records dispatch, without claiming
the person enabled the provider. On device, test denied camera access,
missing settings support and returning unchanged from both panes.

### Photo selection

The Blood host presents Apple's image-only PHPickerViewController using
PhotosUI. Only the foreground BloodView's own controller may present it.
A second picker cannot replace a pending request. After selection, item
providers load one at a time, with at most 20 results and a combined
128 MiB budget for accepted image bytes. Leaving the screen or entering
the background abandons the load and wipes buffered data. The app
receives cancellation on backgrounding. The drive script's synthetic
selection remains separate.

In Files, Take Photo requests one still through UIKit's full-screen
camera. The host checks camera availability and authorization before
presenting it. UIKit handles the initial permission prompt. After
confirmation, Blood passes the original image through an NSItemProvider
to the same bounded loader and single-photo form. The app does not save
the image to Photos. One-image library choices, including note pictures,
keep using PHPicker. Both routes share the active sheet ticket.

On a physical device, verify first use, access denied, cancel, retake,
confirmation, rotation and backgrounding during capture and loading.
Check that cancel leaves the folder unchanged, that the image is upright
and that no photo is added to the system library. Check an iPad and a
simulator without a camera as well.

Run check/photos.sh with the pinned compiler and run the picker and
media_queue tests in the assembled app. Run `check/bindings.sh ASSEMBLY`
to compile the assembled picker, share sheet, Quick Look, export, camera
and decoder bindings into Darwin IR. Set `CLANG=clang-19` to also emit
unsigned arm64 iOS objects. The script prints the temporary output path
and runs `check/phone-ir.sh` to reject desktop-only Objective-C classes
and missing callback roots. Linking and on-device testing are separate.
On iPhone and iPad verify cancellation, delayed iCloud downloads, partial
failure, backgrounding during import, repeated presentation and large
selections. Verify linking against PhotosUI in a real SDK.

### Sharing from the app

The live Blood host presents UIActivityViewController from the active
BloodView. Files use file URLs. Text and PNG data use typed item providers
with a writable buffer wiped when the sheet finishes or is abandoned.
The system and the chosen destination may keep their own copies.
The photo picker and share sheet use the same presentation slot. Only a
completed activity reports success. Dismissal and system errors have
distinct results. Backgrounding stops the sheet and clears its data.

Run check/photos.sh and the picker tests with synthetic inputs. On iPad
check popover placement in portrait and split view. On both phones and
tablets check text copying, PNG names and exact bytes, file URLs, denied
activities, cancellation and transitions to a recipient app.

### Quick Look

Blood supplies a single NSURL through the native QLPreviewController
data source. The live host uses the system temporary directory and the
shared private preview folder. The existing file screen deletes its copy
on close and lock. The phone host also clears leftovers on launch,
backgrounding and shutdown. Use synthetic documents to verify a preview,
a failed open, page changes, locking while open, unexpected termination
and cleanup on the next launch. Check the Files app and the app switcher
for unintended visibility. The system framework is QuickLook.

### Import from Files

For one file, the app asks UIDocumentPickerViewController for access to
the selected URL in place. The read uses NSFileCoordinator and runs on
an operation queue. The caller supplies a size limit. Only a regular
file is read, with its name returned separately from its contents. A
backgrounded or abandoned request discards any late bytes. A folder or
multiple selection cannot satisfy this request.

Run check/documents.sh on Linux with synthetic files. Check a local file,
an iCloud download, an unavailable provider, cancellation, empty files
and the exact size limit on device. Verify that backgrounding during a
read releases access when the coordinator finishes. No broad Files
permission or extra copy in the app's Documents directory is required.

### Save to Files

The live host reserves the Files sheet and queues a single source file
on the serial media worker. The worker writes to a private temporary
directory and discards the input buffer. While the write is pending,
a second picker cannot replace it. A full or closed queue refuses the
request without opening Files.

Only the UI thread presents UIDocumentPickerViewController in copy mode.
The picker delegate must return a destination before the app reports
success. Cancellation before presentation prevents a late worker result
from opening Files. If the worker has already handed the file to the UI,
the UI removes it when the sheet closes. Otherwise the worker removes
its cancelled output before the next write. Startup removes leftovers
from a previous process. Cleanup never targets a destination in Files.

A simulator launched with VB_SCRIPT and the headless walk retain the
recorded save so their later choose steps can find it. Outside those
fixtures, unsupported requests fail and persistent preferences use the
shared file-backed settings. A list of passwords that was exported or
imported can be deleted: the picker's right to that one file is kept in
memory as a bookmark (`document_right`, `phone_media.delete`) until no page
speaks of it. The file is deleted, not put into the Trash by us; whether
a cloud folder keeps it under Recently Deleted was not tried, and the app
says that it may.

Run check/sheets.sh with the path of a fresh iOS assembly. On December
29 the Linux synthetic suite passed 37 tests in debug and release on
patched Blood 0.0.25. It covers a real worker writing temporary sample
bytes, cancellation before and after staging, late completion, failure
to present and a full queue. It uses a synthetic Files delegate.

On device, check a successful save, a renamed destination, a provider
refusal, cancellation, and leaving the screen. With a large synthetic
export, verify interaction during the write. Background during the write
and again during presentation. Check that returning does not open a stale
picker and that a second save is independent.

### Automatic backup folder

The dedicated folder request opens a single directory in Files. Blood
creates the bookmark while holding access to the original picker URL.
The existing serial worker resolves bookmarks and coordinates atomic
replacements using Foundation. Only the last directory component is
displayed. An expired grant or failed write must prompt the user to
choose the folder again.

Use `check/sheets.sh` and `check/documents.sh` for simulated grants,
filename limits, cancellation and provider errors. On an iPhone, check
a generated test backup in a disposable folder. Test a rename, restart,
revocation and an unavailable iCloud provider. Verify no second copy
appears, and that a failed replacement leaves the previous file intact.

### Live QR scan

A Scan page that another device of the vault opened does not bring up iOS's
question for the camera where it was never answered: it shows "Allow camera",
and that press asks (`camera_unasked`). Opened by a press, it asks at once.

The phone uses the shared Blood scanner and Vision delegate. AVFoundation
permission, startup and shutdown run off the main thread. The preview layer
tracks the Blood camera slot in points, with no horizontal mirror for the
rear camera. Scripted walks still use synthetic camera answers. The scanner
only reads codes. Files uses the system camera described above.

The preview uses the Blood slot's opacity. When the slot scrolls past a
clip edge, a layer mask crops the visible region without changing the
camera's scale. The mask is removed when the preview returns fully into
view. A hidden or departing slot hides the preview.

Run `check/scan-clip.sh` for synthetic geometry checks. On device, scroll
the scanner across a clip edge, then restore it. Check the image stays
aligned, the rounded corners remain visible and the preview disappears
behind a dismissed screen.

Run `check/scan-worker.sh` for ownership and cancellation, then run
`check/sheets.sh` against a fresh phone assembly to check cancellation,
permission denial and exclusion of other pickers. On an iPhone, verify
first-use permission, denial and return from Settings, portrait orientation,
clipping during transitions, repeated scans and dismissal during startup.
Use synthetic codes. Background and close during scanning, check that the
camera indicator clears and that no late result reaches a new screen.

### Local Inbox reminders

The live phone schedules the shared Blood reminders through UserNotifications.
It asks for alerts asynchronously. Either user choice completes the question.
A system error leaves the request eligible for retry on a later launch.
The request body contains only the localized count and instructions.
Turning reminders off removes scheduled and delivered notices. Scripted
walks use the existing test host.

Run `check/reminders.sh` for calendar and permission ownership tests.
Check allow, deny, background during the prompt, locale, a time zone change
and cancellation after a synthetic Inbox clears on an iPhone. The cloud
checks do not request permission or send notifications.

### Help pages and images

The live iPhone host loads the help index and its images through the shared
Blood URLSession delegate. Each request has a separate ticket and runs off
the main thread. Leaving the request, backgrounding and closing the app
cancel outstanding work. Scripted sessions keep their local fixtures.

Run `check/downloads.sh` for the URL filter and reply lifetime. Run
`check/sheets.sh` to exercise two overlapping downloads during photo
selection. On iOS, use a controlled test endpoint and synthetic content to
verify redirect rejection, response limits, background cancellation and a
successful retry. The Linux tests make no network requests.

### Optional password health check

When the owner of an open test vault enables the existing health check,
the live phone routes its range jobs through the same Blood range service
as the Mac. The service accepts only a five-digit hexadecimal prefix and
uses a fixed endpoint, padding, a response size limit and no redirects.
The help URL and image handlers are separate. Cancelling a request or
backgrounding the app discards its pending result.

Run `check/downloads.sh` with the synthetic responder. It records request
metadata in memory and never contacts the service. In an assembled phone
workspace, `check/sheets.sh` tests concurrent requests, cancellation and
ticket ownership, then checks the exported startup, background and close
scopes. That final check substitutes the application state and renderer.
The full app build and offline device checks remain separate.

## List and file menus

The shared Blood list handles menus on both phones. A short tap on a row
opens it. After 400 ms on the same control, the iOS router asks the row for
its menu. The finger's release is consumed only if the menu opened. A real
phone can request one UIKit impact at that point. The scripted host and
the headless driver skip feedback.
A resize or safe-area change cancels a pending hold. Until the next frame
updates the row positions, the router ignores touch presses and releases.
Keyboard and VoiceOver actions stay available.

On the patched 0.0.25 iOS toolkit, VoiceOver exposes Show menu as a custom
action on enabled rows that advertise it. The anchor comes from the row
frame, so it also works without a prior tap. Blood handles the selection.

Cmd+F on a hardware keyboard focuses Search on an unlocked, unobscured
list. UIKit keeps its usual text editing commands. Blood checks the list
again on delivery so a shortcut cannot return from a detail or replace a
sheet. Run `check/find.sh ASSEMBLY/pkg/ui` for the UIKit declaration check
and synthetic Blood tests. On a device verify both compact and wide lists,
a focused editor, a presented picker, the app switcher and lock on return.
Also verify VoiceOver Escape and a leading-edge swipe dismiss the Help or
error overlay on the unlocked list, then clear a filter after Search blurs.
In Files, check both gestures from a nested folder. A menu or sheet
should dismiss first. Each subsequent gesture should open just the
parent folder. An unfiltered root list should leave both gestures to the system.

With a hardware keyboard, try Left and Right in a synthetic photo gallery.
Only an unmodified arrow with an adjacent photo should advance the current
rendered slot. A pending image, active pinch, zoomed view, text editor or
covering sheet should leave the key to UIKit. Test both ends, switch apps
and return, then close and reopen the gallery while a frame is pending.

* Run `check/hold.sh ASSEMBLY` with a disposable iOS workspace. It uses
  the toolkit's headless iOS surface and a synthetic button. Replacing
  the entry in the same list slot cancels a hold. Redrawing the same
  entry leaves its hold intact.
* Run `check/voice.sh TOOLKIT/pkg/ui` with Clang 19. This checks the
  localized resources and compiles the unsigned host against test headers.
* On device, use synthetic entries and folders. Compare taps, long presses,
  a scroll that cancels a hold, and dismissal by tapping outside or using
  Escape. Verify no page opens on release, no action repeats on a delayed
  frame and the current Move to destination is disabled. Check portrait,
  landscape, safe areas, Settings and a background transition during a hold.
* With VoiceOver, invoke Show menu on two different rows without touching
  the screen. Confirm the correct anchor, action labels, dismissal and
  focus after returning. Repeat on a phone with haptic feedback disabled.

## Bundled translations

Set `WORDS` to a directory of language JSON files to build the shared
`words.pack` resource. The host reads a loose language table first and
retains the small English file when present. A missing or invalid table
falls back to English. With no directory, the app uses its built-in text.
The system menu action labels are separate UIKit resources.

Run `check/words.sh ASSEMBLY` against a disposable phone workspace to
exercise the packer and Blood reader with generated labels, plurals, a
loose override, a damaged pack and an empty bundle.

### Gallery pinch and pan

UIKit recognizes a pinch only if Blood finds its midpoint inside the
current visible gallery image. UIKit sends cumulative scale and view
coordinates. Blood converts them into successive changes and moves the
image inside a fixed frame. The gesture stops on cancellation, layout
changes or leaving the foreground. No image bytes cross this input path.

Run `sh ios/ui_shell/check/pinch.sh "$assembled"` on Linux with the
assembled iOS workspace and its matching compiler and store. It uses a
synthetic image ID with the shared zoom code and a test model. Run
`sh ios/ui_shell/check/check.sh "$BLOOD_SRC/pkg/ui"` with the pinned
iOS toolkit to check the Objective-C host against local test headers.

On an isolated iOS test build, open a synthetic photo, pinch around an
off-center detail, drag with both fingers, then return to normal size.
Check that the title, arrows and Done remain fixed and respond to taps.
Repeat after moving to a different photo, dismissing and reopening the
gallery, and suspending during a gesture. Verify that swiping Back and
scrolling outside the image still work. This requires a UIKit runtime.

### Card and ID capture

An open Card or ID form on iOS offers **Take Photo** while it has room
for another picture. The Files choice stays available. The system camera
returns one confirmed still to the same Blood form and image reader.
Only IDs ask the reader for barcodes. The camera does not save the form.

Run `sh ios/ui_shell/check/item-still.sh` from the checkout to test the
Blood handlers with a recording host and synthetic bytes. It checks
the capture request, cancellation, invalid replies and a form change
while the system picker is up, in both debug and release.

On a test phone, use only synthetic images. Check denied camera access,
cancel, retake and confirm. Verify a single tile after confirmation, no
tile after cancellation, and no fifth photo action on a full form.
Switch away during capture and verify that closing or locking the form
discards a late result. Verify that the original file chooser still works.
