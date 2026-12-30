# What the Mac app asks of macOS outside its views

2026-12-26. Swift read at vultisig/vulti `3f6bfc16`, paths under `apple/`. Upstream Blood v0.0.23 (f3fc22cb) and dev (940b4d7e).
Found by a search for Apple's names, then read; not a compiler's list. **Nothing here ran on a Mac.** What Apple's classes offer is
from memory wherever it is not in the Swift itself; the probes in `reports/handoff/mac/ui/shell.md` check what is built.

## Answer

- **Nearly all of it can be reached from Blood without Swift.** Two things have only a Swift interface, as far as I remember:
  - **CryptoKit's Secure Enclave keys.** Security's C functions make the same kind of key, but it is stored in another form. Decision 36: a small Swift file stays for them (`shell-keys.md`).
  - **The import from Passwords** (`ASCredentialImportManager`). Not on the first-vault path.
- **Extensions need a separate bundle, not Swift** (`shell-native.md`). Not proven.
- **`pkg/objc` needs no change** for what is built here. It is the same on dev.

The answers used below:

| | |
|---|---|
| **std** | Blood's own library or an upstream package has it |
| **C** | a C function of Apple's, called straight from Blood |
| **objc** | Objective-C, reached through `pkg/objc` |
| **Swift only** | no C or Objective-C interface that I know of |
| **built** | in `blood/ui_shell`. What the Mac has run is in `reports/handoff/mac/ui/shell-mac.md` and `shell-mac-2.md`; **new** means not yet |

## Keys and secrets

| What | Swift | Blood |
|---|---|---|
| Keychain items: read, add, delete, creation date; two places, access group | `Shared/Core/Identity.swift:55-151` | C, **built** (`keychain.blood`). Upstream's `ui.desktop` has only get, set, delete: no group, no accessibility class, no data-protection flag |
| Co-signer's items, passcode needed | `Identity.swift:507-563` | C, **built**. Only the watch app makes one |
| Identity key in the Secure Enclave | `Identity.swift:176-191, 324-331` | **Swift only** (CryptoKit): one small file, **written** (`mac/ui-shell/keys`), called from `blood/ui_keys` |
| Quick key, with user presence on each use | `DeviceKeys.swift:57-89, 141-150` | the same |
| SSH keys, the same | `SshAgent.swift:105-125, 155-165` | the same |
| Software keys, SHA-256 (CryptoKit) | `Identity.swift:195-215`, `DeviceKeys.swift:94-125`, others | std and the ports; no key handling is changed here |
| Touch ID or password | `DeviceKeys.swift:30-47` | objc, **built** (`auth.blood`) |
| Random bytes | `Wire.swift:170`, `AgentRotation.swift:161` | std (`std.sys.Random`) |
| Clipboard: concealed, this Mac only, cleared after 60 s and at quit | `Clipboard.swift:11-61` | objc; the `secure` session's |

## Camera and pictures

| What | Swift | Blood |
|---|---|---|
| Camera, frames, QR code by Vision | `Mac/QRScanner.swift:83-175` | objc and one C function, **built** (`camera.blood`). The preview is an NSView for the `system` session's slot |
| QR code in a picture (`CIDetector`) | `Shared/UI/EmergencyModel.swift:299-304`, `BrowserBridge.swift:441-446` | objc. **Built with Vision instead,** the reader the camera uses; whether both read the same pictures is not shown |
| Text and licence barcode on a card or an ID | `ItemScan.swift:34-50` | objc, **built, new** (`picture.blood`) |
| Reading, shrinking, writing PNG and JPEG (ImageIO) | `PictureCodec.swift:12-95`, `Photos.swift:24-123`, `ItemScan.swift:24-273`, `FileViews.swift:308`, `ItemViews.swift:862` | C, **built, new** (`picture.blood`): pixels, a photo without its metadata, the key's picture as PNG and JPEG. `ItemScan.cropped` is the iPhone's. Upstream's `pkg/image` reads no HEIC |
| Drawing a QR code (Core Image) | `Common.swift:123-140`, `EmergencyViews.swift:684-702` | the screens draw their own (`blood/ui_app/core/qr.blood`) |
| Photo picker, `ShareLink`, Quick Look | `PhotoViews.swift:18`, `EmergencyViews.swift:283, 316, 436, 564`, `RootView.swift:257, 1181, 1212`, `FileViews.swift:154` | objc, **built, new** (`show.blood`) |
| A photo from an iPhone (Continuity Camera) | `PhotoViews.swift:51-65`, `VultiMacApp.swift:56` | objc, **built, new** (`iphone.blood`): a responder made here behind the window, and macOS's own menu item. The least certain part |
| A PDF's first page | `FileViews.swift:286-300` | objc (PDFKit), **built, new** (`picture.blood`) |
| Help, Privacy, Terms | `HelpViews.swift:797-1140` | **no web view:** the Swift draws `https://vulti.org/help.json` itself and keeps the last copy in the caches folder. `fetch.blood` and the screens |

## The app as a program

| What | Swift | Blood |
|---|---|---|
| Lock when the Mac sleeps, the screen locks or another account is switched to; look again when the app comes to the front | `Mac/VultiMacApp.swift:173-196` | objc and C (IOKit, for sleep), **built** (`lock_on.blood`), **new**: by the bell, and the Mac waits for the lock |
| Lock when idle: any key, click, scroll or move | `VultiMacApp.swift:150-154` | `ui`'s own events may do; else objc |
| Open at login | `Mac/SshAgentService.swift:21-33` | objc, **built** (`login_item.blood`) |
| Menu bar item, menus | `VultiMacApp.swift:66, 71-92` | objc; the `system` session's |
| One copy at a time | `VultiMacApp.swift:16-26` | objc, **built** (`app.blood`) |
| Links, files opened with the app, the import's activity | `VultiMacApp.swift:109-126` | objc, app delegate; the `system` session's |
| Clean-up at quit | `VultiMacApp.swift:131-136` | objc, app delegate |
| Reminder of unsynced saves | `UnsyncedReminder.swift:81-116` | objc, **built, new** (`reminder.blood`). `ui.desktop` shows a notification now, not at a set day and hour |
| Settings (`UserDefaults`) | `HealthModel.swift:47`, `Iroh.swift:41, 135-142`, `HelpViews.swift:115, 156`, others | C (`CFPreferences`), **built** (`settings.blood`): the same file and kinds of value |
| Computer's and account's name | `VultiMacApp.swift:200-204`, `SharingModel.swift:37` | objc and C, **built, new** (`words.blood`) |
| Dates, times, "yesterday", sizes, numbers as the Mac writes them | `EntryList.swift:512-532`, `Words.swift:110`, others | C and objc, **built, new** (`words.blood`). To be compared with the Swift's lines on the Mac |
| Values from Info.plist | `MacShared.swift:44-47` | C (`CFBundle`), **built** (`app.blood`) |
| Open a web page or the camera's settings, show a file in Finder | `QRScanner.swift:142-147`, `ExtensionInstall.swift:113-118` | objc, **built, new** (`open.blood`), with the AutoFill settings (`VaultViews.swift:1820`) |
| Find a browser, open a page in it | `BrowserExtensionViews.swift:39, 52-54` | objc, **built, new** (`open.blood`) |
| Vibration | `QRScanner.swift:171` | objc, one line. `Haptics.swift` does nothing on the Mac |
| Log | `Connection.swift:450-465` | C, through a shim: `os_log` is a macro |

## Files and other programs

| What | Swift | Blood |
|---|---|---|
| Choosing and saving files | `fileImporter`, `fileExporter` in 7 view files | objc, **built, new** (`panel.blood`). `ui.desktop` has panels, but they stop the window, take only file extensions and have no message |
| Move a file to the Trash | `AppModel.swift:2840` | objc, **built, new** (`kept.blood`) |
| Backup folder kept by bookmark; coordinated write | `Backup.swift:94-122` | objc, **built, new** (`kept.blood`). The Swift's bookmark is an ordinary one, not security-scoped, for the app is not sandboxed; this is the same kind |
| App group folder | `MacShared.swift:44-50`, `BrowserService.swift:34-38` | objc, **built** (`app.blood`). The quick store and the main vault's files are in it |
| Notice from the AutoFill extension | `SharedContainer.swift:461, 592-601` | C, **built, new** (`notice.blood`): asked for by the app's timer, no callback |
| File lock | `SharedContainer.swift:525` | std |
| Shared folder of two accounts on one Mac | `SharedFolder.swift` | std |
| Sockets for SSH, browser and agents; the other side's account | `SshAgent.swift:266-400`, `BrowserBridge.swift:618-690` | std (`std.os.unix_listen_with_mode`, `UnixPeer.uid`) |
| Which program is on the socket (name) | `SshAgent.swift:332-352` | C, **built, new** (`asker.blood`) |
| **Is it our own helper?** Code signature by audit token; started by a browser? | `BrowserBridge.swift:498-590` | C and objc, **built** (`peer.blood`), its rules tested on Linux. **No socket may open before it has been seen to refuse a stranger on the Mac** |
| Native-messaging manifests, extension copies | `BrowserService.swift:85-141`, `ExtensionInstall.swift:39-110` | std |
| Safari extension: state, settings page | `BrowserExtensionViews.swift:49, 65` | objc, **built, new** (`open.blood`) |
| Passkeys and code logins listed with the system | `PasskeyList.swift:24-121` | objc, **built, new** (`listed.blood`) |
| Import from Passwords | `CredentialExchange.swift:10-19` | the activity is objc; the import itself **Swift only** |
| Helper programs `vulti-native-host`, `vulti-mcp` | `NativeHost/`, `MCP/`, `Helpers/` | **already Blood:** `blood/helpers`, compared with the Swift (`reports/archive/early/helpers.md`). `mac/ui-shell/helpers.sh` makes the ones for the app, with the app's own socket; the others go only where a test says |

## Network

| What | Swift | Blood |
|---|---|---|
| Listening, connecting, Bonjour | `HostServer.swift:37-198`, `AutoSync.swift:30-45, 2522`, `HostLocator.swift:33`, `LockedInbox.swift:1107`, `Connection.swift:50-110` | `blood/net/bonjour` and std's sockets. macOS asks for the local network on behalf of any of them |
| Bonjour of the system | `HostServer.swift:71-83`, `HostLocator.swift:33`, `AutoSync.swift:30-45, 2522` | C (`dns_sd.h`), **built, new**: `blood/net/nearby_apple`, the layer `nearby_apple.System` of `nearby.Nearby`. A package of its own: the link needs nothing else of this one |
| Has the network changed? | `AppModel.swift:1030-1032, 1076` | not needed: the iPhone's only |
| Addresses of this Mac | `Tailnet.swift:24` | C (`getifaddrs`) |
| Help page, breach check | `HelpViews.swift:864-893`, `BreachCheck.swift:52-105` | objc (`NSURLSession`), **built, new** (`fetch.blood`): macOS's own trust and proxy |
| Relay map | `Tailcat.swift:65-99` | std (`pkg/http`, `pkg/tls`), or `Fetch` |

## The caller check, beside the Swift

The app's end of a helper socket is `door.blood`: the only way to a connection there is through this check, and a stranger is closed unread.

`peer.blood` asks macOS the same things in the same order as `PeerCheck` (`BrowserBridge.swift:495-583`). It differs in two places, both stricter:

- The audit token must be whole (32 bytes). The Swift takes the length it is given.
- Two paths are the same only byte for byte. Swift compares text, so é written in two ways is equal there.

Two things seen in the Swift while porting are in `shell-for-the-owner.md`.

## AutoFill's extension

`mac/ui-shell/extensions/AutoFill.m` is the class macOS starts; everything it decides is `app.fill` (group D's `core/fill`), behind twelve calls for C (`extensions/fill/fill_ext.blood`).

| Question | Answer |
|---|---|
| Who draws the panel? | The Mac's own controls, as SwiftUI does. macOS gives the extension a view of its own, and the toolkit draws only into a window that it opened (`pkg/ui/mac/shell_mac.m`). What stands in it, in which order, and what may be pressed is Blood's: `core/fill_panel.blood`, as plain data. A test holds it to every word of the drawn panel (`screens/d_fill`) in 29 states |
| Which thread? | Calls with the panel's number on the main thread. `run` on another: Touch ID waits in it, and the check ends with that lookup |
| Which key? | The quick key of the shared keychain group, through the one Swift file (`ui_keys`). Never made here: without it, "No vault on this device" |
| Which files? | Those of the app group's folder, laid out as the Swift's, by the app's own disk layer (`core/places`): `shell-keychain-and-files.md` |
| Which limit? | The app's own: the item `get.throttle` in the same keychain service |
| When does the app hear of a code? | When `main/codes-out.json` was written: a notice named `<app group>.codes-out` (`ui_shell.notice.watch`). The app then calls `app.fill.take_pieces` |
| What does macOS list? | A new passkey, and the login whose code was filled, before the request is completed. The app gives the whole list after each rebuild of the store: `app.fill.listing` |

**Two that write at once.** `app.device.Disk.alone(name) { … }` holds a file lock while a file is read and written again: `codes-out.lock`, as in the Swift. `codes-out.json` is written and taken in it, in both programs.
`main/activity.bin` is written by both with no lock, in the Swift too: two lookups at the same moment can lose one line. `alone` would do for it.

## For the screens: how to call it

**What waits goes through `ui_shell.jobs`.** Blood 0.0.23 does not let a forked task use Objective-C blocks or autorelease pools, so no task
can open a panel or ask for a touch. `jobs` runs it on a thread of macOS's instead. It needs only the services `ui_shell.jobs.Entry` and `ui_shell.wait.Dispatch`:

```blood
let t = ui_shell.jobs.start(.Open { ask: ui_shell.panel.Ask { kind: .Csv }, most: 50_000_000 })   // Option<Ticket>, a plain value: keep it in the state
t.answer()   // Option<Answer>, at once: ask in each turn on the drawing thread
t.wait()     // Answer: only in a task, never on the drawing thread
t.leave()    // nobody wants it any more: what comes is wiped
```

| Job | Answers besides `Failed` |
|---|---|
| `Open {ask, most}` | `File {path, bytes}`, `Cancelled`, `TooLarge` |
| `Save {name, bytes}` | `Saved {path}`, `Cancelled` |
| `Folder {ask}`, `Where {bookmark}` | `Folder {path, bookmark}`, `Cancelled`; `Text`, `No` |
| `Write {bookmark, name, bytes}`, `Trash {path}` | `Yes`, `No` |
| `Code {image}`, `Pixels {image, side}`, `Page {pdf, side}`, `Photo {image, most}`, `Read {image, barcodes}` | `Bytes`, `Pixels`, `Pixels`, `Bytes` or `TooLarge`, `Read`; `No`: none there, or no image |
| `Png {pixels}`, `Jpeg {pixels}` | `Bytes`, `No`: the key's picture as a file, and for the other devices |
| `Look {path}` | `Yes` once Quick Look is closed. `leave` closes it (Lock). **Then delete the decrypted copy, in both cases** |
| `Camera`, `CameraStop {camera}` | `Camera {camera}`, `No` (not allowed: offer `open.camera_settings`); `Yes`. Meanwhile `camera.seen(mut bytes)` in each turn, and `camera.view()` once, on the main thread, for the window |
| `Fetch {url, accept, most}` | `Bytes`. A public https page: no cookies, cache or credentials; anything but a whole 200 of at most `most` bytes is `Failed`. For `help.json`: `application/json`, 1 999 999 |
| `Share {what, at}` | `Yes` (a service was chosen and has it), `Cancelled` (closed with nothing chosen), `Failed`. The system's share menu, what `ShareLink` opens: `RootView.swift:257` gives it the code as plain text, no file. See below |
| `Exchange {token}` | `Bytes`, SECRET: the frame of `mac/ui-shell/keys/Exchange.swift`; `Failed`: spent, for another app, or before macOS 26. The token is `ui_shell.exchange.came()`'s, and good once |
| `BreachRange {prefix}` | `Bytes`, the lines `SUFFIX:COUNT`. **Use this for the breach check, not `Fetch`:** five hex digits only, padded, no redirect. At most four at once, as the Swift |
| `Photos {most}` | `Photos` (none if closed) |
| `Touch {reason}` | `Allowed {grant}`, `No`. `grant.claim()` is the check for the key; **end it after the use** |
| `AskToNotify`, `AutofillSettings`, `SafariOn {extension}` | `Yes`, `No`; `Unknown` for the last |
| `List`, `ListAdd`, `ListPick`, `ListClear` | `Yes`, `No` |

The bytes in an answer may be secret: `Answer.wipe`, or wipe them yourself. It also ends a check and stops a camera. Screens C's `app.filer.Filer` is covered: `choose` is `Open`, `save` `Save`,
`folder` `Folder`, `folder_name` `Where`, `write_in` `Write`, `trash` `Trash`.

**"Send code…"**, from the button's click (`at`: the button's place in the window, in points from its top left corner; the menu opens under it):

```
s.ask(.Run, .Share { what: .Text { text: code }, at: ui_shell.show.Spot { x, y, w, h } }, .Sharing { wanted: .Shared })
```

`code` is the job's to wipe. The window goes on meanwhile. Cancel of the run closes the menu by itself, as `.Run` leaves the question. Nothing has to be said for `Yes` or `Cancelled`: the Swift says nothing either.
macOS gets the bytes themselves, and they are overwritten when it is over: at once if nothing was chosen, else when the service says it is done, or after ten minutes. What a service made of them is its own; one of
them copies to the clipboard, and the app does not clear that, as in the Swift. In tests `Told` answers what the test says, by the name "share"; the walks' `Desk` says `Yes`.

**What does not wait** is called directly on the drawing thread: `words` (dates, sizes, names), `open` (sites, settings, browsers, Finder),
`reminder.reschedule`, `asker.program`, `notice`.

**Instead of asking every 100 ms: one bell** (`bell.blood`), a pipe that the window waits on. It says only that something waits, never what.

```blood
let bell = ui_shell.bell.Bell.new()                       // once, for the life of the app; a plain value for the state
sh.fd(bell.fd(), .Rang)                                   // in the shell's declaration, every turn
// on .Rang, in this order:
bell.quiet()                                              // first: what comes after it rings again
while locks.next() is .Some(e) { if e.locks() { lock now } else { look at the shared folder } }
// then each ticket's answer(), the camera's seen(), the iPhone's photo()
```

| What rings it | How it gets the bell | What it was |
|---|---|---|
| Sleep, another account, a locked screen, the app in front | `lock_on.watch(bell)`, once, on the main thread; `None`: do not say that the vault locks by itself | `Watch.next()`: `Sleep`, `OtherAccount`, `ScreenLocked`, `Front` |
| A job's answer | `jobs.start_with(job, bell)` | `Ticket.answer()` |
| A code before the camera | the same, by the job `Camera` | `Running.seen()` |
| A photo from an iPhone | `iphone.open(.Some(bell))` | `Import.photo()` |

- **Lock inside the loop, before the next `next()`.** macOS is held awake from `Sleep` until that call, 30 seconds at most. The Swift locks inside the notice itself; without this the window's next turn could come after
  waking, with the vault open all the while. Do not hand the locking to a job there.
- `notice.watch` has a pipe of macOS's own: `sh.fd(watch.fd(), msg)`, then `came()`.
- **Doors** (`Door.lend`, `AccountDoor.lend`) are descriptors already, for whoever serves them. **`nearby_apple`** calls back only inside its own `next`, on the link's thread: no bell. If the window must hear of what that thread
  found, the thread rings the same bell.
- `app.host.Host.start` for the Mac: `start_with` with the app's one bell. The timer "link" is then only for what the link itself still asks.

**An SSH key on this Mac** (`blood/ui_keys`, over the one Swift file):

```blood
// A new one: its public half makes the blob (sshroot), under which it is kept.
let k = ui_keys.ssh_new();  k.public(mut point);  ui_keys.ssh_keep(store, k, blob)      // show `error()` of the answer; wipe k
// To sign: the key first, then the person, one touch for each signature.
let k = ui_keys.ssh(store, blob)                                                       // none: this Mac no longer has it
//  … Job.Touch { reason } … on Allowed { grant }:
let g = grant.claim();  let ok = k.sign(.Some(g.context()), data, mut der);  g.end();  k.wipe()
```

**The kept agent access** is an item like the others: `ui_shell.keychain.Store { service, group }` with the account `agent-grant`, which the Swift keeps in the app's
own service (`AgentService.swift:29`, `AgentRotation.swift:270-330`). Look at the answer of `delete`: if it is refused, the old access is still there at the next start.

**A site in a named browser:** `open.Elsewhere.open(url, .Some(bundle id))`; whether a program is there: `open.Elsewhere.has(bundle id)`.

**A photo from an iPhone:** `iphone.open()` once for the window, `menu` from the click, `photo` in each turn, `close` at the end.

## Not built

- **Import from Passwords:** Swift only.
- **Drag out,** dropped files, links and files the app is opened with: the toolkit's or the `system` session's.
- **Drawing a QR code:** the screens draw their own.
- **An Apple Watch near by:** Bluetooth is in the phone's and the watch's code only, not in the Mac app.
