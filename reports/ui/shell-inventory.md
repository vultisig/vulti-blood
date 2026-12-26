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
| **built** | in `blood/ui_shell`, compiled for arm64 macOS, not linked and not run |

## Keys and secrets

| What | Swift | Blood |
|---|---|---|
| Keychain items: read, add, delete, creation date; two places, access group | `Shared/Core/Identity.swift:55-151` | C, **built** (`keychain.blood`). Upstream's `ui.desktop` has only get, set, delete: no group, no accessibility class, no data-protection flag |
| Co-signer's items, passcode needed | `Identity.swift:507-563` | C, **built**. Only the watch app makes one |
| Identity key in the Secure Enclave | `Identity.swift:176-191, 324-331` | **Swift only** (CryptoKit). A counterpart in C is **built** (`enclave.blood`), stored differently |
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
| Text on a card or an ID | `ItemScan.swift:34-50` | objc, not built |
| Reading, shrinking, writing PNG and JPEG (ImageIO) | `PictureCodec.swift:12-95`, `Photos.swift:24-123`, `ItemScan.swift:24-273`, `FileViews.swift:308`, `ItemViews.swift:862` | C, not built. Upstream's `pkg/image` was not compared |
| Drawing a QR code (Core Image) | `Common.swift:123-140`, `EmergencyViews.swift:684-702` | objc, not built |
| Photo picker, `ShareLink`, Quick Look | `PhotoViews.swift:18`, `EmergencyViews.swift:283, 316, 436, 564`, `RootView.swift:257, 1181, 1212`, `FileViews.swift:154` | objc (`PHPickerViewController`, `NSSharingServicePicker`, `QLPreviewPanel`), not built. The Swift asks `QLPreviewController`; its Mac counterpart is to be checked |

## The app as a program

| What | Swift | Blood |
|---|---|---|
| Lock when the Mac sleeps, the screen locks or another account is switched to; look again when the app comes to the front | `Mac/VultiMacApp.swift:173-196` | objc, **built** (`lock_on.blood`) |
| Lock when idle: any key, click, scroll or move | `VultiMacApp.swift:150-154` | `ui`'s own events may do; else objc |
| Open at login | `Mac/SshAgentService.swift:21-33` | objc, **built** (`login_item.blood`) |
| Menu bar item, menus | `VultiMacApp.swift:66, 71-92` | objc; the `system` session's |
| One copy at a time | `VultiMacApp.swift:16-26` | objc, **built** (`app.blood`) |
| Links, files opened with the app, the import's activity | `VultiMacApp.swift:109-126` | objc, app delegate; the `system` session's |
| Clean-up at quit | `VultiMacApp.swift:131-136` | objc, app delegate |
| Reminder of unsynced saves | `UnsyncedReminder.swift:81-116` | `ui.desktop` shows a notification now, not at a set day and hour; that is objc, not built |
| Settings (`UserDefaults`) | `HealthModel.swift:47`, `Iroh.swift:41, 135-142`, `HelpViews.swift:115, 156`, others | C (`CFPreferences`), **built** (`settings.blood`): the same file and kinds of value |
| Computer's and account's name | `VultiMacApp.swift:200-204`, `SharingModel.swift:37` | objc (`NSHost`); the account from std |
| Values from Info.plist | `MacShared.swift:44-47` | C (`CFBundle`), **built** (`app.blood`) |
| Open a web page or the camera's settings, show a file in Finder | `QRScanner.swift:142-147`, `ExtensionInstall.swift:113-118` | std for web pages and Finder (`ui.desktop`: `open_url`, `reveal_file`). `open_url` takes only `http`, `https` and `mailto`, so the settings link is one call by objc, not built |
| Find a browser, open a page in it | `BrowserExtensionViews.swift:39, 52-54` | objc, not built |
| Vibration | `QRScanner.swift:171` | objc, one line. `Haptics.swift` does nothing on the Mac |
| Log | `Connection.swift:450-465` | C, through a shim: `os_log` is a macro |

## Files and other programs

| What | Swift | Blood |
|---|---|---|
| Choosing and saving files | `fileImporter`, `fileExporter` in 7 view files | std (`ui.desktop`: `open_files`, `save_file`) |
| Backup folder kept by bookmark; coordinated write | `Backup.swift:94-122` | objc (`NSURL`, `NSFileCoordinator`), not built. The app is not sandboxed, so a path may do: to be decided |
| App group folder | `MacShared.swift:44-50`, `BrowserService.swift:34-38` | objc, **built** (`app.blood`). The quick store and the main vault's files are in it |
| Notice from the AutoFill extension | `SharedContainer.swift:461, 592-601` | C, not built |
| File lock | `SharedContainer.swift:525` | std |
| Shared folder of two accounts on one Mac | `SharedFolder.swift` | std |
| Sockets for SSH, browser and agents; the other side's account | `SshAgent.swift:266-400`, `BrowserBridge.swift:618-690` | std (`std.os.unix_listen_with_mode`, `UnixPeer.uid`) |
| Which program is on the socket (name) | `SshAgent.swift:332-352` | C (`getsockopt`, `proc_pidinfo`), not built. `std.os.UnixPeer.pid` is empty on a Mac |
| **Is it our own helper?** Code signature by audit token; started by a browser? | `BrowserBridge.swift:498-590` | C and objc, **built** (`peer.blood`), its rules tested on Linux. **No socket may open before it has been seen to refuse a stranger on the Mac** |
| Native-messaging manifests, extension copies | `BrowserService.swift:85-141`, `ExtensionInstall.swift:39-110` | std |
| Safari extension: state, settings page | `BrowserExtensionViews.swift:49, 65` | objc, not built |
| Passkeys and code logins listed with the system | `PasskeyList.swift:24-121` | objc, not built |
| Import from Passwords | `CredentialExchange.swift:10-19` | the activity is objc; the import itself **Swift only** |
| Helper programs `vulti-native-host`, `vulti-mcp` | `NativeHost/`, `MCP/`, `Helpers/` | **already Blood:** `blood/helpers`, compared with the Swift (`reports/helpers.md`). They run on a test socket only: the app's own path is left out on purpose and has to be added |

## Network

| What | Swift | Blood |
|---|---|---|
| Listening, connecting, Bonjour | `HostServer.swift:37-198`, `AutoSync.swift:30-45, 2522`, `HostLocator.swift:33`, `LockedInbox.swift:1107`, `Connection.swift:50-110` | `blood/net/bonjour` and std's sockets. macOS asks for the local network on behalf of any of them |
| Has the network changed? | `AppModel.swift:1030-1032, 1076` | C (`nw_path_monitor`) with a block, not built |
| Addresses of this Mac | `Tailnet.swift:24` | C (`getifaddrs`) |
| Help page, breach check, relay map | `HelpViews.swift:864`, `BreachCheck.swift:82-95`, `Tailcat.swift:65-99` | std (`pkg/http`, `pkg/tls`) |

## The caller check, beside the Swift

`peer.blood` asks macOS the same things in the same order as `PeerCheck` (`BrowserBridge.swift:495-583`). It differs in two places, both stricter:

- The audit token must be whole (32 bytes). The Swift takes the length it is given.
- Two paths are the same only byte for byte. Swift compares text, so é written in two ways is equal there.

Seen while porting, in the Swift as well, and **not changed:**

- If the app cannot read its own team (`ownTeamId` gives nil), it asks only for a valid signature and the right place, as for an ad-hoc build. A signed app that hits an error there is less strict without saying so.
- The app registers its helper with seven browsers, but only Google's, Brave's and Mozilla's teams count as "started by a browser". Edge, Vivaldi, Arc and Chromium do not, so an agent's fill is not answered there.

## Still missing on the first-vault path

The Swift file for existing keys (decision 36), and the coordinated backup if a backup is part of it. What is built waits for the Mac.
