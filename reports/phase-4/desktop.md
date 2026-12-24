# Phase 4 survey: Windows/Linux desktop app and browser extension

Source: `worktrees/usage-overflow` (read only; nothing built or run). Lines are `wc -l`.

Headline:
- The desktop already shares its protocol engine with Android: `build.gradle.kts` compiles `android/vault/src/main/java` (all but `com/vulti/app/**`, so `engine/` and `notes/`: 21,033 lines together) and `bindings/kotlin` in place. Those are **not** counted below. Apple rewrites that engine in Swift.
- What is written separately per app is the layer above: `DesktopModel.kt` (5,045) against Android `Controller.kt` (5,352) + `ui/Model.kt` (649) and Apple `AppModel.swift` (3,362) + `SharingModel.swift` (446).
- `core/` and `agent/` import no Compose. The coupling is to threads, AWT images, files, sockets and `Platform`.

Categories: A pure logic; B logic tied to platform services; C view code; D glue, entry points, build; T tests. Each file has one category (its dominant one), so mixed files are counted whole.

## 1. Files

"-" under core calls: none. "via engine": reaches the Rust core through the Android engine's objects (`VaultSession`, `QuickTier`, `Vaults`, `AutoSync`). Core calls list the notable direct ones, not every object method. Counterparts are matched by name and header comment, not read line by line. Under Apple ; Android, `app/` and `engine/` are under `android/vault/src/main/java/com/vulti/`.

| Part | File | Lines | Cat | Does | Platform APIs | Core calls (uniffi) | Apple ; Android |
|---|---|--:|:-:|---|---|---|---|
| desktop | Main.kt | 173 | D | entry: single instance, window, menus, theme | AWT, Compose window | - | VultiMacApp.swift ; MainActivity, VultiApp |
| desktop | core/DesktopModel.kt | 5045 | B | state machine: setup, unlock, add, rename, locked Get/Add, sharing, files, browser host, keys | threads, AWT images/clipboard, files; all of Platform (48 lines) | via engine; generatePassword, parseOtpauth, sharedDigest, memberShare, normalizeVaultName, normalizeLoginUrl, maxFileSize | UI/AppModel+SharingModel.swift ; app/Controller.kt, ui/Model.kt |
| desktop | core/UiState.kt | 1392 | A | every screen and action as types, UI strings | java.nio.file.Path only | types only (Entry, FoundLogin, PendingSave, Totp) | UI/AppModel.swift enums ; app/ui/Model.kt |
| desktop | core/AgentRotations.kt | 769 | A | agent password rotation: grant, propose, arm, fill, commit; secrets/notes edits | none (clock, SecureRandom) | generatePassword, defaultPasswordStyle, normalizeHost, via VaultSession | AgentRotation.swift ; none |
| desktop | core/AgentMcpLocal.kt | 325 | A | local agent MCP server: JSON-RPC, tool schemas, dispatch | none | via AgentRotations | AgentMCP.swift ; none |
| desktop | core/BrowserBridge.kt | 443 | B | extension protocol: request dispatch, frames, PeerCheck | streams, sockets, process info, ImageIO | parseOtpauth, totpCode, totpFromSecret | BrowserBridge.swift ; none |
| desktop | core/LocalSocket.kt | 225 | B | Unix socket server with peer credentials | libc JNA (SO_PEERCRED, getpeereid) | - | Mac/BrowserService.swift ; none |
| desktop | core/WindowsCaller.kt | 303 | B | Windows peer check and AF_UNIX listener | ws2_32/kernel32 JNA | - | BrowserService.swift PeerCheck ; none |
| desktop | core/SingleInstance.kt | 101 | B | one app per account, argument hand-over | file lock, TCP loopback | - | OS-provided ; OS-provided |
| desktop | core/SharedFolder.kt | 552 | B | folder shared between OS accounts: packages, blobs, inbox, owner and member | files, ownership checks | fileBlobId, isFileBlobId, maxBlobSize; sealShare, takeIn via VaultSession | SharedFolder.swift+Sharing.swift ; engine/Sharing.kt (no folder) |
| desktop | core/DesktopStore.kt | 353 | B | engine DeviceStore on disk (slots, blobs, filler) | files | isFileBlobId | Storage.swift+SharedContainer.swift ; app/FileStore.kt |
| desktop | core/SetupHost.kt | 232 | A | setup host state machine (1, 2, 3 devices) | none (SecureRandom) | SetupSession, createVaultUnlocked, ownIdentity, decoyEntry, VaultLog, KeyShare | Setup.swift ; engine/Engine.kt |
| desktop | core/GuestHost.kt | 262 | B | listen/advertise/QR/accept/relay loop for setup and rename | TCP, mDNS via Advertiser, tailcat/iroh, threads | SessionInitiator, SecureSession, qrWithVault, qrWithTailcat, readOffer | HostServer.swift, Link.swift ; engine/Link.kt |
| desktop | core/RenameHost.kt | 114 | A | rename-vault host steps | none | KeyShare, Vault, SessionPurpose | Unlock.swift RenameHost ; engine/Engine.kt |
| desktop | core/KeyLink.kt | 366 | A | "picture on every device" messages over open links | threads | HiddenPicture, EmergencyKey | EmergencyModel.swift ; engine/PictureLink.kt |
| desktop | core/EmergencyKeys.kt | 225 | B | emergency key check, pixels in/out, key PNG with chunks | AWT, ImageIO, files | EmergencyKey, KeyShare | EmergencyKey.swift, PictureCodec.swift ; engine/Emergency.kt, app/PictureCodec.kt |
| desktop | core/Mdns.kt | 257 | B | DNS-SD advertise and browse | JmDNS, NetworkInterface | - | HostLocator.swift, Connection.swift (Bonjour) ; app/Nsd*.kt |
| desktop | core/ModelConfig.kt | 95 | B | injected network factories, timeouts, failure lines | files, factories | VultiException | none ; engine EngineConfig |
| desktop | core/Prefs.kt | 80 | B | device settings, rate-limit counts, reminder, iroh trial counts | JSON file | - | UserDefaults in AppModel ; SharedPreferences in Controller |
| desktop | core/Reminder.kt | 76 | B | 10:00 daily unsynced reminder schedule | Path, clock, timezone | - | UnsyncedReminder.swift ; app/Reminder.kt |
| desktop | core/QrCodes.kt | 125 | B | QR encode, QR/PDF417 decode | ZXing, ImageIO | - | QRScanner/CardScan.swift ; app/QrScanner.kt, Pdf417.kt |
| desktop | core/Photos.kt | 66 | B | re-encode photo as clean JPEG, max 4096 | AWT, ImageIO | - | Photos.swift ; app/PhotoPrep.kt |
| desktop | core/PdfPages.kt | 47 | B | render decrypted PDF pages in memory | PDFBox, AWT | - | QuickLook ; app/Preview.kt |
| desktop | core/FilePeek.kt | 33 | B | list thumbnail or text peek | BufferedImage | FileRef | FileViews.swift ; engine/FilePeek.kt |
| desktop | core/DroppedFiles.kt | 48 | B | expand dropped folders | files | - | DroppedFiles.swift ; app/ShareActivity.kt |
| desktop | core/Fs.kt | 71 | B | owner-only atomic writes | NIO, POSIX modes | - | Storage.swift ; FileStore.kt |
| desktop | agent/RemoteAgent.kt | 658 | B | headless member for an AI agent's server: join, get, add, edit, grants | files, mDNS factories, threads | via engine; PasswordStyle, SecondFactor | none ; none |
| desktop | agent/AgentMcp.kt | 555 | B | remote agent MCP server over stdio | stdin/stdout, threads | via RemoteAgent | none ; none |
| desktop | agent/AgentSaves.kt | 76 | B | record of the agent's saves (hashes only) | files | - | none ; none |
| desktop | agent/SealedGrants.kt | 22 | B | sealed grants file | files | engine GrantStore | none ; none |
| desktop | agent/AgentMain.kt | 123 | D | vulti-agent CLI entry | argv, files | - | none ; none |
| desktop | platform/Platform.kt | 268 | D | OS seam interfaces, device name, default clipboard | AWT clipboard, InetAddress | DeviceKeyProvider, IdentityKeyProvider | DeviceKeys.swift protocols ; engine interfaces |
| desktop | platform/PlatformFactory.kt | 37 | D | choose platform by OS name | reflection | - | none |
| desktop | platform/PlatformCheck.kt | 188 | D | hardware diagnostic command | all of Platform | - | none |
| desktop | platform/common/Ec.kt | 175 | A | P-256 point/key/signature encodings | java.security | VultiException | CryptoKit ; java.security |
| desktop | platform/common/KeyWindow.kt | 87 | A | device-key authorization window | clock | VultiException | LAContext grace ; Keystore auth window |
| desktop | platform/common/LazyKeys.kt | 57 | A | open keys on first use, retry | - | IdentityKeyProvider | none |
| desktop | platform/common/Cameras.kt | 53 | A | one camera at a time, last error | concurrency only | - | none |
| desktop | platform/common/NativeHost.kt | 212 | A | native-messaging manifests; what Platform.open may launch | Path (pure) | - | Mac/ExtensionInstall.swift ; none |
| desktop | platform/common/SoftKeys.kt | 203 | B | software P-256 keys and PQ identity seed | java.security, SecretStore | newPqIdentitySeed | DeviceKeys.swift (SEP) ; Keystore |
| desktop | platform/common/TrayReminder.kt | 50 | B | tray-icon notification | AWT SystemTray | - | UnsyncedReminder.swift ; app/Reminder.kt |
| desktop | platform/dev/DevPlatform.kt | 288 | B | development platform with software keys | files, java.security | IdentityKeyProvider | simulator paths ; none |
| desktop | platform/dev/DevCamera.kt | 47 | B | still-picture fake camera | ImageIO | - | none |
| desktop | platform/linux/LinuxPlatform.kt | 278 | B | Linux Platform assembly | XDG paths, processes, JNA | IdentityKeyProvider | none |
| desktop | platform/linux/TpmKeys.kt | 371 | B | TPM2 device and identity keys | tpm2-tss JNA, /dev/tpmrm0 | IdentityKeyProvider | SecureEnclave ; Keystore |
| desktop | platform/linux/TpmWire.kt | 162 | A | TPM2 structure marshalling | none | - | none |
| desktop | platform/linux/SecretService.kt | 133 | B | keyring storage | libsecret JNA | - | Keychain ; Keystore |
| desktop | platform/linux/Polkit.kt | 132 | B | user check | polkit (D-Bus/process) | - | LocalAuthentication ; BiometricPrompt |
| desktop | platform/linux/LinuxSession.kt | 123 | B | session lock events | logind/screensaver D-Bus | - | NSWorkspace ; screen-off receiver |
| desktop | platform/linux/LinuxAccounts.kt | 91 | B | account ids, shared folder ownership | NIO unix attributes | - | MacShared.swift ; none |
| desktop | platform/linux/LinuxNotifications.kt | 111 | B | notification | org.freedesktop.Notifications | - | UNUserNotificationCenter ; NotificationManager |
| desktop | platform/linux/LinuxWifi.kt | 130 | B | join Wi-Fi | NetworkManager D-Bus | - | WifiScan.swift ; app/ui/WifiScan.kt |
| desktop | platform/linux/V4l2Camera.kt | 457 | B | camera, MJPEG/YUV to image | V4L2 via libc JNA | - | AVFoundation ; CameraX |
| desktop | platform/windows/WindowsPlatform.kt | 176 | B | Windows Platform assembly | DPAPI, registry, Shell32 | IdentityKeyProvider | none |
| desktop | platform/windows/WindowsKeys.kt | 285 | B | TPM keys | NCrypt JNA | IdentityKeyProvider | SecureEnclave ; Keystore |
| desktop | platform/windows/WinApi.kt | 141 | B | JNA declarations | ncrypt, combase | - | none |
| desktop | platform/windows/WinRtGuid.kt | 65 | A | WinRT parameterised GUIDs | none | - | none |
| desktop | platform/windows/WindowsHello.kt | 179 | B | user check | WinRT UserConsentVerifier | - | LocalAuthentication ; BiometricPrompt |
| desktop | platform/windows/WindowsSession.kt | 113 | B | session lock events | Win32 window, WTS | - | NSWorkspace |
| desktop | platform/windows/WindowsAccounts.kt | 231 | B | SIDs, ACLs, shared folder | advapi32 JNA | - | MacShared.swift ; none |
| desktop | platform/windows/WindowsClipboard.kt | 88 | B | secret copy excluded from history | user32 JNA | - | Clipboard.swift ; ClipboardManager flags |
| desktop | platform/windows/WindowsWifi.kt | 136 | B | join Wi-Fi | wlanapi JNA | - | WifiScan.swift ; app/ui/WifiScan.kt |
| desktop | platform/windows/MfCamera.kt | 536 | B | camera | Media Foundation COM | - | AVFoundation ; CameraX |
| desktop | ui/Desktop.kt | 165 | B | file dialogs, dark mode, capture protection, icon | AWT FileDialog, JNA | - | NSOpenPanel ; Activity results |
| desktop | ui/App.kt | 434 | C | window root, screen switch, sheets, shortcuts | Compose | - | RootView.swift ; app/ui/Screens.kt |
| desktop | ui/Common.kt | 573 | C | shared widgets, code display | Compose | totpCode | Common.swift ; Screens.kt |
| desktop | ui/Vault.kt | 1399 | C | list, detail, pending saves (holds some row/label/date logic) | Compose | openSiteUrl, wifiQr, loginLabelName | VaultViews.swift ; VaultList.kt, EntryScreens.kt |
| desktop | ui/Locked.kt | 1006 | C | locked home, scan, codes, status | Compose | - | RootView.swift ; Screens.kt, Inbox.kt |
| desktop | ui/Forms.kt | 788 | C | login/item/file forms (date, TOTP, card-number helpers) | Compose, ImageIO | parseOtpauth, totpFromSecret, wifiFromQr, idFromBarcode, itemPhotos | ItemViews.swift ; EntryScreens.kt |
| desktop | ui/Settings.kt | 629 | C | settings, rename, activity, backup, import | Compose | activityMaxShown | RootView/Backup/ImportViews.swift ; SettingsScreens.kt |
| desktop | ui/Help.kt | 675 | C | help sheet text and drawing | Compose | - | HelpViews.swift ; Help.kt, HelpScreens.kt |
| desktop | ui/Key.kt | 466 | C | setup choice and emergency key screens | Compose | - | EmergencyViews.swift ; Screens.kt |
| desktop | ui/Docs.kt | 283 | C | docs/privacy/terms pages | Compose | HelpPages (engine) | HelpViews.swift ; HelpScreens.kt |
| desktop | ui/Health.kt | 264 | C | password health | Compose | openSiteUrl | HealthViews.swift ; HealthScreens.kt |
| desktop | ui/LongList.kt | 244 | C | long-list sections and tiles | Compose | - | VaultViews.swift ; LongList.kt |
| desktop | ui/FileExplorer.kt | 230 | C | folder explorer | Compose | - | FileViews.swift ; FileExplorer.kt |
| desktop | ui/FileDrag.kt | 131 | C | drag file to folder | Compose | - | FileViews.swift ; FileDrag.kt |
| desktop | ui/NoteScreen.kt | 148 | C | note editor screen | Compose | - | NoteEditor.swift ; NoteScreen.kt |
| desktop | ui/ShareGraph.kt | 162 | C | share progress drawing | Compose | - | CodeLinkViews.swift ; ShareGraph.kt |
| desktop | ui/LoginAsks.kt | 157 | C | bot login ask cards | Compose | - | LoginAskViews.swift ; LoginAskScreens.kt |
| desktop | ui/Agent.kt | 111 | C | agent access sheet and banner | Compose | - | AgentViews.swift ; none |
| desktop | ui/QrArt.kt | 106 | C | styled QR drawing | Compose, ZXing | - | Common.swift ; QrArt.kt |
| desktop | ui/SetupChoice.kt | 105 | C | choose-your-setup screen | Compose | - | EmergencyViews.swift ; SetupChoice.kt |
| desktop | ui/JoinSteps.kt | 86 | C | join steps | Compose | - | CodeLinkViews.swift ; JoinSteps.kt |
| desktop | ui/Theme.kt | 128 | C | theme | Compose | - | Common.swift ; Theme.kt |
| desktop | ui/Icons.kt | 87 | C | vector icons | Compose | - | SF Symbols ; Icons.kt |
| desktop | ui/Lattice.kt | 34 | C | background drawing | Compose | - | Common.swift ; Lattice.kt |
| desktop | test: desktop/core/ (18 files) | 6303 | T | tests | JVM, Compose uiTest | loopback runs against the real core | apple/Tests ; android/engine-test |
| desktop | test: desktop/platform/ (2 files) | 159 | T | tests | JVM, Compose uiTest | loopback runs against the real core | apple/Tests ; android/engine-test |
| desktop | test: desktop/platform/common/ (3 files) | 378 | T | tests | JVM, Compose uiTest | loopback runs against the real core | apple/Tests ; android/engine-test |
| desktop | test: desktop/platform/linux/ (2 files) | 324 | T | tests | JVM, Compose uiTest | loopback runs against the real core | apple/Tests ; android/engine-test |
| desktop | test: desktop/platform/windows/ (2 files) | 277 | T | tests | JVM, Compose uiTest | loopback runs against the real core | apple/Tests ; android/engine-test |
| desktop | test: desktop/ui/ (11 files) | 2681 | T | tests | JVM, Compose uiTest | loopback runs against the real core | apple/Tests ; android/engine-test |
| desktop | test: notes/ (1 files) | 109 | T | tests | JVM, Compose uiTest | loopback runs against the real core | apple/Tests ; android/engine-test |
| desktop | build.gradle.kts + settings.gradle.kts | 304 | D | build; compiles android engine, notes and bindings in place | Gradle | - | - |
| extension | background.js | 1596 | B | worker: host/site rules, page fill and form heuristics, steps, agent watch, popup message router | chrome.tabs/scripting/storage/runtime/action/commands, DOM | native messaging only | SafariExtension reuses it |
| extension | content.js | 188 | B | capture submitted logins; notice sign-in fields | DOM, MutationObserver | - | same file in Safari |
| extension | popup.js | 911 | C | popup pages, i18n lookup, generate options, codes | DOM, chrome.runtime, Intl | - | same file |
| extension | popup.html | 372 | C | popup markup and CSS | HTML/CSS | - | same |
| extension | manifest.json | 59 | D | MV3 manifest | - | - | same |
| relay | src/main.rs (non-test, lines 1-337) | 337 | B | frame relay browser/MCP to app socket, starts app | Unix socket/uds_windows, process spawn | none (serde_json only) | apple/NativeHost/main.swift, apple/MCP/main.swift |
| relay | src/main.rs (tests, 338-474) | 137 | T | unit tests | - | - | - |
| relay | Cargo.toml | 14 | D | manifest | - | - | - |
| host | src/main.rs | 226 | B | DEV-ONLY host: status/query/save with a file key (Unix only) | files, stdio | vulti_core directly: QuickStore, normalize_host, dkg, VaultLog | Mac app |
| host | Cargo.toml | 14 | D | manifest | - | - | - |

Not in the totals: `extension/_locales/*/messages.json` (3,457 lines of translations), icons, `desktop/README.md` (160), `PLATFORM-TESTING.md` (288).

## 2. Totals

| Part | A | B | C | D | T | Total |
|---|--:|--:|--:|--:|--:|--:|
| desktop | 4,009 (10.6%) | 14,182 (37.6%) | 8,246 (21.8%) | 1,093 (2.9%) | 10,231 (27.1%) | 37,761 |
| desktop without tests | 4,009 (14.6%) | 14,182 (51.5%) | 8,246 (30.0%) | 1,093 (4.0%) | – | 27,530 |
| extension | 0 (0.0%) | 1,784 (57.1%) | 1,283 (41.0%) | 59 (1.9%) | 0 (0.0%) | 3,126 |
| relay | 0 (0.0%) | 337 (69.1%) | 0 (0.0%) | 14 (2.9%) | 137 (28.1%) | 488 |
| host | 0 (0.0%) | 226 (94.2%) | 0 (0.0%) | 14 (5.8%) | 0 (0.0%) | 240 |

Reading of the table:
- Desktop's true A is small (4,009), but much of B is logic with a thin platform edge: `DesktopModel.kt` alone is 5,045 of the 14,182.
- The extension has no A: every file touches `chrome.*` or the DOM.

## 3. State machines

| Machine | Where | Lines | Compose | Platform calls | Specified once? |
|---|---|--:|---|---|---|
| `DesktopModel` (screen, back stack, flow id, vault, link) | core/DesktopModel.kt | 5,045 | none | 48 lines use `platform.`; 10 executors (114-120, 327, 343, 392); AWT clipboard image | No. APP-UI.md is prose |
| `Screen` + `UiState` + `DesktopActions` | core/UiState.kt: Screen from 26, UiState 598-815, DesktopActions 816-1392 | 1,392 | none | `java.nio.file.Path` in actions | Screen names and words follow APP-UI.md; no transition table |
| `SetupHost` (1/2/3 devices) | core/SetupHost.kt | 232 | none | SecureRandom; network behind `GuestHost` | Wire: yes (APP-PROTOCOL.md 443-598) |
| `GuestHost` (offer, accept, relay, pump) | core/GuestHost.kt | 262 | none | sockets, mDNS, tailcat, threads | Messages yes; timeouts and threading no |
| `RenameHost` | core/RenameHost.kt | 114 | none | none | Yes (APP-PROTOCOL.md 958-1010), closely enough to implement once |
| `KeyLink` (picture on every device) | core/KeyLink.kt | 366 | none | threads | Yes (APP-PROTOCOL.md 1340) |
| `AgentRotations` (grant → start → arm → fill → commit/abort) | core/AgentRotations.kt | 769 | none | clock only | SPEC.md 6.22 |
| `FolderOwner` / `FolderMember` | core/SharedFolder.kt 346-552 | 207 | none | files, ownership | APP-PROTOCOL.md 2167 |
| Browser request policy (approve, rate limit, locked or unlocked) | DesktopModel.kt 4385-4723 | 339 | none | user check | SPEC.md 8.4 gives messages; the locked/unlocked branches are only in code |
| Extension watches (`stepWatch`, `agentWatch`, pending save, asked code) | background.js | - | n/a | chrome.storage, timers | Partly (SPEC.md 6.22) |

`DesktopModel` sections (first lines): browser extension host 452 and 4385-4723; unlock 940; setup 996; one-device and auto backup 1059-1355; restore 1356; emergency key screens 1437-1891; scan and camera 1892-2094; engine listener and runner 2095-2337; unlocked and automatic sync 2338-2637; items, notes, files 2719-3238; lock 3239; folders 3350; sharing owner 3409-3602, member 3603; import 3742; backup/export 3859; rename 4055; add device 4157; locked Get/Add 4219; codes and asks 4757-5045.

**"Every screen as state" against a shared core.** The shape is right: one immutable `UiState` goes out, `DesktopActions` calls come in, and tests draw screens from fixtures (`ui/Fixtures.kt`). What a C-ABI core would have to change:
- `UiState`/`Screen` are Kotlin object graphs holding engine and uniffi types. They would need a byte encoding.
- `DesktopActions` is not all one-way messages: it has synchronous returns (`generatePassword`, `matchesTypedName`, `usageOf`, `sharedFileHere`, `shownThere`, `askOwnerCode`, `myAsk`) and callbacks (`saveNote`, `notePicture`, `addNotePicture`, `photoBytes`).
- Effects are called inline (user check, camera, clipboard, dialogs, notification, Wi-Fi join). They would become requests out and results back.
- Text is translated (`tr`) as the state is built, so the core would own i18n.
- Secrets sit in state (form passwords), so the encoding needs the same zeroing and no-logging rules.
- Apple's and Android's screen sets differ (passkeys, share sheet, watch). A shared model needs per-platform capability flags.

So: share the flows one at a time (bytes in, events out), not `UiState` as a whole.

## 4. The extension

| Logic in JavaScript | Where (background.js unless said) | Could move? |
|---|---|---|
| Allowed origin, host of a tab | `hostOf` 43, `ownFrame` | Stays: it must be decided from the browser's own values |
| "Same site" rule, shared-suffix list | `SHARED_SITES` 65, `siteOf` 68 | **Move**: the core already has `normalize_host` with the public suffix list (vulti-core quick.rs:121). Native host request, or WASM |
| Login form detection and fill, sign-up detection, submit button choice | `fillInPage` 184-398 (215 lines) | Stays JS: runs in the page on live DOM. The text heuristics (regexes over labels) could be a WASM classifier over a field description, but a content-script WASM costs CSP and load trouble |
| Card fields | `cardInPage` 412-509 | Same. Expiry parsing is pure but tiny. `CARD_PROVIDERS` (1460-1468) is data that could come from the app |
| Change-password form | `fillChangeInPage` 515-643 (129) | Same as login. Android `CardFill.kt`/`AutofillPolicy.kt` hold related rules over a different field model |
| After-submit verdict for agents | `agentProbe` 659-696, `watchAfter` 705-798 | Probe stays; the verdict (`went`, `other`, `frameGone`) is pure over counts and could move behind the host, at the cost of a chatty channel |
| Multi-step sign-in | `stepProbe` 863, `continueSteps` 886 | Stays (timers, tabs) |
| Captured login to offer saving | content.js 1-188; pending/filled digests 110-170 | Stays. It must not send every typed password to the app |
| Native messaging | `native` 85, router 1080-1428, popup.js | Framing is already Rust (relay). Message shapes could come from one schema |
| Code countdown and next code, popup state | popup.js, router | Stays |

Behind the native host, the worker would keep: DOM work, tab and frame targeting, session storage and badge. What can leave is policy (site identity, card-provider list, password options), a few hundred lines at most. The extension is mostly DOM code, so sharing it with Swift/Kotlin buys little; the one gain that matters is a single site-identity rule.

On the app side the protocol is what is duplicated: `BrowserBridge.kt` (443) and `BrowserBridge.swift` (682) implement the same 13 request types. `vulti-host` implements 3 of them in Rust, and `vulti-relay` parses none.

## 5. Best candidates to share first

"Now" counts copies that exist today. Ranked by duplication × size ÷ entanglement.

| # | Candidate | Desktop files (lines) | Other copies (lines) | Boundary | Stays behind | Risk |
|--:|---|---|---|---|---|---|
| 1 | Local agent: rotation + MCP | AgentRotations.kt (769), AgentMcpLocal.kt (325) | AgentRotation.swift (1,036), AgentMCP.swift (375) | MCP JSON line in → reply line out; fill host in → fill JSON; fill report in; "ask the user" event out, choice in | socket, consent sheet, vault session handle | Needs vault ops from inside the core; `requestAccess` blocks on the user, so it must become two calls. Passwords cross to the extension. No Android copy |
| 2 | Browser bridge protocol | BrowserBridge.kt (443; framing and PeerCheck stay, lines 307-443) | BrowserBridge.swift (682) | request JSON bytes + `fromBrowser` flag → reply bytes, with actions as events | sockets, PeerCheck, QR decode (or move too), user checks | Calls block on user approval; needs the async event form |
| 3 | Browser request policy | DesktopModel.kt 4385-4723 (339) | Mac `BrowserService.swift` (not read in detail) | typed request → need-approval(reason) → result | the approval itself, window raise | Decoy and locked branches are security-critical and subtle. Do right after 2 |
| 4 | Setup and rename hosts | SetupHost.kt (232), RenameHost.kt (114) | Setup.swift (566), Unlock.swift RenameHost (file 531), engine/Engine.kt (part of 3,232) | per peer: message bytes in → message bytes out; events (show QR n, joined, done) | QR drawing, transport, device keys (callback) | Best specified on the wire. Keys behind callbacks; interop with old app versions |
| 5 | Shared folder packages | SharedFolder.kt (552) | SharedFolder.swift (482), Sharing.swift (504) | bytes + owner uid + name in → file writes and vault ops out | directory I/O, ownership check | Ownership check is the only trust root; TOCTOU if split badly. Mac and desktop only |
| 6 | Vault store layout on a device | DesktopStore.kt (353), Fs.kt (71) | Storage.swift (847), app/FileStore.kt (421) | get/put/list/remove(name, bytes) | paths, permissions, atomic write | On-disk compatibility and filler indistinguishability must be byte-exact |
| 7 | Picture on every device | KeyLink.kt (366) | engine/PictureLink.kt (389), EmergencyModel.swift | message bytes in/out, PNG chunks | connections, pixels | Small protocol; holds picture key in memory |
| 8 | Emergency key image handling | EmergencyKeys.kt (225) | EmergencyKey.swift (1,199, mostly other things), PictureCodec.swift (99), engine/Emergency.kt (466), app/PictureCodec.kt (89) | RGBA + size in → RGBA/PNG out | image decode from HEIC etc., file dialogs | Exact pixel handling; a lossy path destroys the key |
| 9 | Password style fitting and setup-code parsing | AgentRotations.kt 94-137, BrowserBridge.kt SetupCode | AgentRotation.swift (same alphabets at line 137) | (style, max) → string; (text, host) → TOTP | nothing | Very low. Small, but a good first Blood trial; belongs in vulti-core genpass/totp |
| 10 | Site identity for all clients | - | extension `siteOf`; Kotlin `siteToHost`/`withoutWww`/`shownSite` (engine); core `normalize_host` | host string in → site string out | DOM and tab code | Low. Fixes a bug (section 7) |
| 11 | Daily reminder schedule | Reminder.kt (76) | UnsyncedReminder.swift (121), app/Reminder.kt (145) | (now, zone offset, oldest save) → next fire time or cancel | the notification and alarm | Low; time zones |
| 12 | List, folder and drop rules left in views and the model | DroppedFiles.kt (48), Vault.kt helpers, DesktopModel notes on drops (2955-3075) | DroppedFiles.swift (53), Android/Swift views | strings and entry JSON in → rows out | drawing | Scattered; `ListModel`/`FileTree` already shared Kotlin, so the gain is for Apple |
| 13 | Unlocked flows of the model (lock/idle, sharing choices, import, backup) | DesktopModel.kt | Controller.kt, AppModel.swift | action → effects + state | everything platform | Largest prize (thousands of lines) and highest cost; not strings in/out. Only after 1-4 prove the event pattern |

Outside my area but larger than any of these: the engine (`AutoSync.kt` 3,847 and `AutoSync.swift` 3,678; `Store.kt` 3,026; `Quick.kt` 1,256 and `QuickTier.swift` 1,240).

Desktop-only, so no duplication to remove now: `agent/` (RemoteAgent 658, AgentMcp 555, AgentSaves 76, SealedGrants 22, AgentMain 123). Its pure protocol would move cheaply once 1 exists.

## 6. What can never move

"Never" means it must remain native or JavaScript; some could be rewritten in Rust with OS bindings, but not as shared cross-platform logic.

| What | Lines |
|---|--:|
| Compose views (desktop C) | 8,246 |
| `platform/windows/` except WinRtGuid (device keys, Hello, DPAPI, WTS, ACL, clipboard, Wi-Fi, camera) | WindowsKeys 285, WindowsHello 179, MfCamera 536, WinApi 141, others 744 (Platform 176, Session 113, Accounts 231, Clipboard 88, Wifi 136) |
| `platform/linux/` except TpmWire (TPM, Secret Service, polkit, logind, notifications, Wi-Fi, camera) | LinuxPlatform 278, TpmKeys 371, V4l2Camera 457, SecretService 133, Polkit 132, LinuxSession 123, LinuxWifi 130, Accounts 91, Notifications 111 |
| `platform/` seam, factory, check; `ui/Desktop.kt` | 268 + 37 + 188 + 165 |
| Peer-credential sockets | LocalSocket 225, WindowsCaller 303 |
| mDNS binding (JmDNS), single instance, PDF rendering | 257 + 101 + 47 (mDNS and locking could be Rust crates; the Apple/Android OS services would still be preferred) |
| Page-DOM code in the extension, content.js, popup | fillInPage, cardInPage, fillChangeInPage, probes, content.js 188, popup.js 911, popup.html 372 |
| Entry points | Main.kt 173, AgentMain 123 |

## 7. Bugs and inconsistencies (found by reading; none reproduced)

1. **extension/background.js:68-74, `siteOf` is not the public suffix list.** Second-level suffixes outside `co|com|org|net|ac|gov|edu|ne|or` collapse: `a.gob.mx` → `gob.mx`, so two unrelated owners count as one site. It gates which frames get a login (990, after a user's Get) and which get card data (1491). The app and core use the PSL.
2. **background.js:1491-1497, `cardHosts` does not apply `sharedSite`**, unlike `fillFrames` (990): on `a.github.io`, an embedded `b.github.io` frame is a card target.
3. background.js:152, 1119, 1166: pending save, identifier username and last-login card also carry across `siteOf` without `sharedSite`.
4. background.js:1277 hardcodes a 30 s TOTP period (`left > -27`, `left + 30`) for the next code; `continueSteps` (886-) uses `period`. The `code-ask-status` reply (BrowserBridge.kt) sends `next` with no period.
5. content.js:28 `TEXTISH` omits `input[type=number]`, which background.js:212 fills: a numeric customer-number username is filled but not captured on save.
6. docs/SPEC.md 8.4 table lags the code: `used` (3956) lacks `on`, `added`, `codeId`; `agent-filled` (3961) lacks `reason`, `after_submit`. BrowserBridge.kt's header comment (lines 5-28) lacks `cards`, `generate`, `used`.
7. desktop/README.md "Layout": omits `agent/`; lists password import under `core/`, where no such file exists (it is engine `PasswordImport.kt`).
8. crates/vulti-host/src/main.rs:52 uses `std::os::unix` with no `cfg`, so the crate cannot compile on Windows (matters only if a whole-workspace build runs there). Its status reply is `dev:true` with no `locked`, as documented.
9. Duplicated constants that can drift: agent password alphabets (AgentRotations.kt:106-109, AgentRotation.swift:137-139); the frame limit 1 MiB (relay, host, BrowserBridge.kt).

Checked and fine: the desktop does not read the `url` field of `save`, as SPEC.md 8.4 says.
