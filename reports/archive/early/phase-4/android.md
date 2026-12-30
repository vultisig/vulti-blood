# Phase 4 survey: Android

Source read only: `worktrees/usage-overflow/android`. Lines are `wc -l`. Kotlin only (no Java; `.gradle.kts` excluded). Categories from each file's imports, header and uniffi calls; large files were read by section, not line by line. Nothing was built or run.

## 1. Totals

| Cat | Meaning | Files | Lines | % |
|---|---|--:|--:|--:|
| A | pure logic, no Android API | 28 | 9056 | 17.2 |
| B | logic tied to platform services/IO | 44 | 21004 | 39.8 |
| C | view code | 31 | 11679 | 22.1 |
| D | glue / entry | 2 | 726 | 1.4 |
| T | tests, incl. engine-test and debug/device checks | 39 | 10278 | 19.5 |
| | **all** | 144 | **52743** | 100 |

Non-test: 42465 lines; A+B = 30060 (71%). `engine/` alone: 20453 (A 8842, B 11487), with **no `android.*` import at all**.

### Sharing between builds

| Build | Compiles from the phone app | Evidence |
|---|---|---|
| Desktop | all of `vault/src/main/java` except `com/vulti/app/**`: i.e. **`engine/` (all 40 files) and `notes/NoteEditor.kt`**, plus `bindings/kotlin`, `i18n` | desktop/build.gradle.kts, `sourceSets` |
| Wear OS | **`engine/` (all), `android/shared/` (BluetoothLink, DeviceRadio, Keys)**, `bindings/kotlin`, `i18n`; not `notes/`, not `app/` | android/watch/build.gradle.kts, `sourceSets` |
| engine-test | `engine/*.kt` + bindings, plain JVM | android/engine-test/run.sh |

So `engine/` is already a shared Kotlin core for phone, watch and desktop. A Blood core would mainly remove the **Swift/Kotlin** duplication (apple/Shared/Core), not Android/desktop duplication. Android/desktop duplication is above the engine: Controller vs DesktopModel/UiState, and the two Compose UIs.

## 2. File table

Paths are under `android/vault/src/main/java/com/vulti/` unless longer. Apple names are under `apple/Shared/` unless longer; desktop names under `desktop/.../com/vulti/desktop/`. "(shared)" = desktop compiles this very file. Core calls = top-level uniffi functions and main objects.

| File | Lines | Cat | Does | Platform APIs | Core calls | Apple | Desktop |
|---|--:|:-:|---|---|---|---|---|
| engine/AppLinks.kt | 161 | B | which site's login another app may have (asset links, or user) | HttpURLConnection | — | — | — |
| engine/AskFirst.kt | 130 | A | types for a bot asking before it gets a login | — | activityLine; AskFirstLogin | Core/LoginAsks | (shared) |
| engine/AutoSync.kt | 3847 | B | no-QR sync, locked inbox/records, code asks, bot asks | ServerSocket, threads, queues, SecureRandom | SessionInitiator/Responder, readOffer, sealDevicePackage, sealLoginGrant, sealUnsyncedNote, sharedLogins, totpCode, changedSince, grantItem, activityBoxSize | Core/AutoSync, LockedInbox, CodeAsks, LoginAsks | (shared) |
| engine/AutofillPolicy.kt | 109 | A | trusted browsers, site of a fill request, OTP/username field heuristics | — | — | (AutoFill ext; OS gives the domain) | BrowserBridge (other) |
| engine/Backup.kt | 77 | A | encrypted backup, restore, CSV export | InputStream | — | Core/Backup | (shared) |
| engine/BlobPipe.kt | 107 | A | file blob want/blob/none over a session | byte streams | fileBlobId, isFileBlobId, maxBlobSize | Core/BlobStore | (shared) |
| engine/CodeImport.kt | 119 | A | plan placing imported TOTP codes on logins | — | parseCodeExport/Transfer, parseOtpauth, planCodeImport | UI/ImportViews | (shared) |
| engine/Connections.kt | 94 | A | in-memory list of open sessions | concurrent list | — | Core/Connections | (shared) |
| engine/CosignPhone.kt | 370 | B | phone side of the watch co-signer session | threads, SHA-256 | enrollPart, sealEnrollPart, totpJoin, nextCosignerId, newEnrollSeed, readOffer | Core/CosignPhone, CosignOwner | (shared) |
| engine/CosignWatch.kt | 111 | B | watch side of co-signing | threads | readOffer, splitQr | Core/CosignWatch | (shared, unused) |
| engine/Cosigner.kt | 484 | B | co-signer state, join, serve, near check | JCA P-256, queues | cosignUnlock, enrollCosigner, openEnrollPart, sealEnrollPart, enrollPart | Core/Cosigner, CosignLink | (shared) |
| engine/Emergency.kt | 466 | A | emergency key, one-device setup, restore, key check | SecureRandom | createVaultUnlocked, newKeysFinalize, restoreUnlock, sealEmergencyCode, decoy*, emergencyGallery*, isEmergencyKey | Core/EmergencyKey | EmergencyKeys |
| engine/Engine.kt | 3232 | B | all QR runs: setup, unlock, add, rename, emergency, share, co-signer | ServerSocket, InetAddress, threads | SetupSession, ReshareSession, Session*, addDevice/emergency/reshareFinalize, createVaultUnlocked, qrWith*, readOffer, splitQr, ownIdentity, seal* | Core/Setup, AddDevice, Unlock, Connection, HostServer, ShareSession | (shared); SetupHost, RenameHost, GuestHost |
| engine/FilePeek.kt | 18 | A | cut a text preview | — | — | UI/FileViews | FilePeek |
| engine/GetThrottle.kt | 91 | A | rate limit on locked lookups | — (clock, load/save injected) | — | Core/GetThrottle | (shared) |
| engine/Health.kt | 108 | B | password health and HIBP range fetch | HttpURLConnection | passwordHealth, breachPrefixes | Core/BreachCheck, HealthModel | (shared) |
| engine/HelpPages.kt | 175 | B | download, cache, parse help.json | HttpURLConnection, File | — | UI/HelpViews | (shared) |
| engine/IdentityCheck.kt | 75 | A | own identity against roster at launch | SHA-256 | — | Core/Identity | (shared) |
| engine/Iroh.kt | 372 | B | iroh transport (JNA to libvulti_net) | JNA, streams | — | Core/Iroh | (shared) |
| engine/Items.kt | 65 | A | build/edit typed items | — | itemKinds, itemTitle, folderPath | Core/Items | (shared) |
| engine/JoinProgress.kt | 120 | A | who has joined a pairing run | — | — | Core/JoinProgress | (shared) |
| engine/Json.kt | 241 | A | hand-written JSON codec for frames | — | — | Foundation JSON; Core/Wire | (shared) |
| engine/Link.kt | 567 | B | live link after unlock: summary/delta/blobs/ping | threads, queues | deltaChanges, sketchFingerprint, fileBlobId, maxBlobSize | Core/Link | (shared); KeyLink |
| engine/ListModel.kt | 564 | A | search, sort, filter, groups, titles | — | normalizeHost, itemSearchText, labelMenu, loginLabels, folderPath | Core/EntryList | (shared) |
| engine/LoginAskWords.kt | 145 | A | owner-facing words for bot asks | — | — | UI/LoginAskViews | (shared) |
| engine/PasswordImport.kt | 257 | A | CSV parse, column match, dedupe plan | charset decoder | parseOtpauth, totpFromSecret | Core/PasswordImport | (shared) |
| engine/PhotoClean.kt | 104 | A | strip JPEG metadata | — | — | Core/Photos | (shared) |
| engine/PictureLink.kt | 389 | B | send the key picture to all devices | executors, queues | EmergencyKey, HiddenPicture | UI/EmergencyModel | (shared) |
| engine/Quick.kt | 1256 | A | locked tier: get, locked add, rebuild, passkeys | — (files via DeviceStore) | quickFind*, QuickStore, passkeyCreate, open*Package, sealFile, sealUnsyncedNote, totpJoin | Core/QuickTier | (shared) |
| engine/Repin.kt | 42 | A | re-pin a device whose PQ key changed | — | — | Core/Refresh | (shared) |
| engine/ShareProgress.kt | 26 | A | progress type | — | — | Core/ShareSession | (shared) |
| engine/Sharing.kt | 59 | A | sharing pane kinds and counts | — | shareKinds, shareableKinds, sharedIds | Core/Sharing | (shared) |
| engine/Store.kt | 3026 | A | on-device layout: slots, decoys, inbox, records, relay, shares | SHA-256, SecureRandom; DeviceStore interface | Vault, VaultLog, VaultSlot, ActivityBox, KeyShare, shareWithCosigner, sealUnsyncedNote | Core/Storage, SharedContainer, LockedInbox | (shared); DesktopStore implements DeviceStore |
| engine/Tailcat.kt | 953 | B | tailcat transport (JNA to libtailcat), dial/listen | JNA, sockets, threads | — | Core/Tailcat | (shared) |
| engine/Tailnet.kt | 61 | B | Tailscale addresses | NetworkInterface, sockets | — | Core/Tailnet | (shared) |
| engine/VaultSession.kt | 1405 | A | unlocked vault: every edit, decoy, sharing, activity, export | SecureRandom, locks | UnlockedVault, VaultLog, KeyShare, memberShare, sharedEntry, recentEntry, seal/openFile, etc. (33 fns) | Core/VaultSession, UnlockedDevice, VaultOps | (shared) |
| engine/WatchLink.kt | 216 | B | byte stream over the watch's message link | streams, threads | — | PhoneWatch/SystemLink | (shared, unused) |
| engine/WebAuthn.kt | 131 | A | passkey request/response JSON, rpId/origin rule | SHA-256, Base64 | passkeyClientDataJson | AutoFill ext / Core/PasskeyList | BrowserBridge |
| engine/Wire.kt | 441 | B | framing, transports, discovery interfaces | TCP Socket | SecureSession, packDelta, packSummary, unpackSync | Core/Wire, Connection | (shared) |
| engine/Words.kt | 115 | A | i18n lookup from classpath JSON | resources, NumberFormat | — | Core/Words | (shared) |
| app/AppIdentity.kt | 32 | B | app label and signing certs | PackageManager | — | — | WindowsCaller |
| app/Autofill.kt | 321 | B | AutofillService: parse AssistStructure, datasets, save | Autofill framework, RemoteViews | totpCode | AutoFill/CredentialProvider… | BrowserBridge |
| app/Biometrics.kt | 38 | B | BiometricPrompt wrapper | BiometricPrompt | — | Core/DeviceKeys | platform/*Hello, Polkit |
| app/CardFill.kt | 166 | B | card autofill datasets | AssistStructure, Dataset | itemTitle | — | — |
| app/CardOcr.kt | 33 | B | photo decode + OCR for card/ID | Bitmap | — | Core/ItemScan | — |
| app/CardScan.kt | 130 | A | card number/expiry/name from OCR lines | — | — | Core/CardScan | — |
| app/Controller.kt | 5352 | B | app state machine between screens and engine | Context, Handler, Executors, SharedPreferences, Uri/DocumentsContract, MediaStore, Toast, Intent | normalizeVaultName, normalizeLoginUrl, parseOtpauth, totpFixedValue, maxFileSize; EmergencyKey, HiddenPicture, KeyShare, Vault | UI/AppModel (+EmergencyModel, SharingModel, AutoSyncModel) | DesktopModel, UiState |
| app/FileStore.kt | 421 | B | DeviceStore on app-private files | File, noBackupFilesDir | isFileBlobId | Core/Storage, SharedContainer | DesktopStore |
| app/FillActivity.kt | 350 | B | biometrics + lookup then answer autofill | Activity, AutofillManager | — | AutoFill/CredentialProvider… | BrowserBridge |
| app/IdScan.kt | 46 | B | PDF417 else MRZ from ID photo | Context (assets) | idFromBarcode, idFromText, idFromPrintedText | Core/ItemScan | — |
| app/IrohTrial.kt | 59 | B | switch/counters, Android network info for iroh | ConnectivityManager | — | Core/Iroh | — |
| app/ItemDates.kt | 34 | A | ISO date <-> display/picker millis | java.time | — | (UI) | (UI) |
| app/MainActivity.kt | 671 | D | hosts Compose, maps Controller to UiState, camera, prompts, Wi-Fi watch | FragmentActivity, ConnectivityManager, photo picker | parseOtpauth | Phone/VultiPhoneApp | Main, ui/App |
| app/NsdAdvertiser.kt | 56 | B | advertise _vulti._tcp; QR bitmap | NsdManager, ZXing | — | Core/HostServer (Bonjour) | Mdns |
| app/NsdAutoSync.kt | 147 | B | advertise/browse for auto sync | NsdManager | — | Core/AutoSync (NWBrowser) | Mdns |
| app/NsdHubFinder.kt | 130 | B | browse hubs | NsdManager | — | Core/HostLocator | Mdns |
| app/PaddleOcr.kt | 209 | B | on-device OCR | ONNX Runtime, Bitmap | — | Vision (Core/ItemScan) | — |
| app/Passkeys.kt | 262 | B | Credential Manager provider + activity | CredentialProviderService (API 34) | passkeyRegister, passkeyAssert | AutoFill ext | — |
| app/Pdf417.kt | 50 | A | PDF417 decode from pixels | ZXing (no Android) | — | Vision | — |
| app/PhotoCamera.kt | 187 | C | in-app camera screen | CameraX, Compose | — | UI/PhotoViews | platform cameras |
| app/PhotoPrep.kt | 77 | B | decode, rotate, scale, re-encode | Bitmap, ExifInterface | maxFileSize | Core/Photos | Photos |
| app/PictureCodec.kt | 89 | B | RGBA <-> PNG/any image | ImageDecoder | — | Core/PictureCodec | Photos |
| app/Preview.kt | 128 | B | show file from memory (image/text/PDF) | PdfRenderer, memfd | — | UI/FileViews | FilePeek, PdfPages |
| app/QrScanner.kt | 129 | B | camera QR scan | CameraX, ZXing | — | Phone/QRScanner | QrCodes, Cameras |
| app/Reminder.kt | 145 | B | daily unsynced-saves notification | AlarmManager, Notification, Receiver | — | Core/UnsyncedReminder | Reminder |
| app/ScanFrame.kt | 79 | B | card frame geometry and crop | Bitmap | — | (UI) | — |
| app/ShareActivity.kt | 199 | B | share-sheet Get/New login | Activity, Intent | normalizeLoginUrl, totpCode | ShareAction/ShareViewController | — |
| app/VultiApp.kt | 119 | B | background lock, clipboard clear, save hand-off | Application, ClipboardManager | — | Core/Clipboard | platform clipboard |
| app/WatchPort.kt | 55 | D | wires phone to watch link | PackageManager | — | Phone/PhoneWatch | — |
| app/ui/AppFill.kt | 50 | C | fill-in-apps question | Compose | — | UI/* | ui/* |
| app/ui/CodeImportScreen.kt | 231 | C | import codes screen | Compose, system APIs (picker/camera/Wi-Fi/autofill settings) | — | UI/ImportViews | ui/Vault |
| app/ui/EntryScreens.kt | 1688 | C | add/edit/detail forms (calls generatePassword, passwordStrength, totp*, wifiQr, openSiteUrl, itemPhotos) | Compose | generatePassword, passwordStrength, totpCode, totpFromSecret, wifiQr, openSiteUrl, itemPhotos | UI/ItemViews, VaultViews | ui/Forms |
| app/ui/Export.kt | 187 | C | backup/CSV UI | Compose | — | UI/BackupViews | ui/Settings |
| app/ui/FileDrag.kt | 131 | C | drag files to folders | Compose | — | UI/FileViews | ui/FileDrag |
| app/ui/FileExplorer.kt | 269 | C | files browser | Compose | — | UI/FileViews | ui/FileExplorer |
| app/ui/Gallery.kt | 88 | C | pick a picture, read its QR | Compose, system APIs (picker/camera/Wi-Fi/autofill settings) | — | UI/* | ui/* |
| app/ui/HealthScreens.kt | 258 | C | password health pages | Compose | openSiteUrl | UI/HealthViews | ui/Health |
| app/ui/Help.kt | 631 | C | help sheets and drawings | Compose | — | UI/HelpViews | ui/Help |
| app/ui/HelpScreens.kt | 338 | C | docs/privacy/terms/version | Compose | — | UI/HelpViews | ui/Docs |
| app/ui/Icons.kt | 75 | C | vectors | Compose | — | — | ui/Icons |
| app/ui/IdCamera.kt | 177 | C | ID capture | Compose | — | UI/* | ui/* |
| app/ui/Inbox.kt | 193 | C | inbox page | Compose | — | UI/InboxViews | ui/Vault |
| app/ui/JoinSteps.kt | 84 | C | pairing steps | Compose | — | UI/RootView | ui/JoinSteps |
| app/ui/Lattice.kt | 34 | C | background grid | Compose | — | UI/Common | ui/Lattice |
| app/ui/LoginAskScreens.kt | 194 | C | bot ask screens | Compose | — | UI/LoginAskViews | ui/LoginAsks |
| app/ui/LongList.kt | 244 | C | recents, sections, site rows | Compose | — | UI/VaultViews | ui/LongList |
| app/ui/Model.kt | 649 | C | UiState and actions passed to screens (data only) | Compose | — | UI/* | ui/* |
| app/ui/NoteScreen.kt | 161 | C | note page | Compose | — | UI/NoteEditor | ui/NoteScreen |
| app/ui/QrArt.kt | 118 | C | styled QR | Compose | — | UI/Common | ui/QrArt |
| app/ui/ScanCard.kt | 312 | C | card/ID scan flow | Compose | — | UI/* | ui/* |
| app/ui/Screens.kt | 2219 | C | root screen switch, most flows' screens | Compose | — | UI/RootView | ui/Locked, App |
| app/ui/SettingsScreens.kt | 694 | C | settings | Compose, system APIs (picker/camera/Wi-Fi/autofill settings) | activityMaxShown | UI/RootView | ui/Settings |
| app/ui/SetupChoice.kt | 115 | C | setup picker | Compose | — | UI/RootView | ui/SetupChoice |
| app/ui/ShareGraph.kt | 206 | C | share progress drawing | Compose | — | UI/SharingModel | ui/ShareGraph |
| app/ui/Theme.kt | 108 | C | theme | Compose | — | UI/Common | ui/Theme |
| app/ui/VaultList.kt | 983 | C | unlocked list | Compose | — | UI/VaultViews | ui/Vault |
| app/ui/WifiScan.kt | 204 | C | Wi-Fi form and join (calls wifiFromQr) | Compose, system APIs (picker/camera/Wi-Fi/autofill settings) | wifiFromQr | UI/* | ui/* |
| notes/NoteEditor.kt | 704 | C | Markdown editor (text edits + Compose) | Compose | — | UI/NoteEditor | (shared, same file) |
| shared/BluetoothLink.kt | 191 | B | phone-watch Bluetooth socket | Bluetooth classic | — | PhoneWatch/SystemLink | — |
| shared/DeviceRadio.kt | 85 | B | BLE nearby check | BLE advertise/scan | — | PhoneWatch/DeviceRadio | — |
| shared/Keys.kt | 317 | B | Keystore identity, quick and slot keys | AndroidKeyStore, StrongBox, JCA | newPqIdentitySeed; implements IdentityKeyProvider, DeviceKeyProvider | Core/DeviceKeys, Identity | platform/*Keys, TpmKeys |
| watch/watch/WatchActivity.kt | 147 | C | watch screen | Compose, Activity | — | Watch/WatchHome | — |
| watch/watch/WatchModel.kt | 234 | B | watch app state over CosignWatch | Keyguard, Handler, permissions | — | Watch/WatchModel | — |
| watch/watch/WatchSecrets.kt | 72 | B | co-signer state sealed by Keystore | AndroidKeyStore, File | — | Core/SharedContainer (keychain) | — |
| watch/watch/Wrist.kt | 31 | B | on-wrist sensor | SensorManager | — | (watchOS gives it) | — |
| vault/src/debug/java/DemoActivity.kt | 544 | T | debug-only screens with fake data | Activity, Compose, PdfDocument | — | — | test ui/Fixtures |
| app/devicetest/MainActivity.kt | 248 | T | on-device core check with hardware keys | Keystore, Activity | openSharePackage, sealSharePackage, reshareFinalize, newPqIdentitySeed, sharedLogins | Harness | — |
| vault/src/androidTest/java/PaddleOcrDeviceTest.kt | 19 | T | JVM/device unit test | JUnit | — | Harness/* | — |
| vault/src/test/java/CardFillTest.kt | 34 | T | JVM/device unit test | JUnit | — | Harness/* | — |
| vault/src/test/java/CardScanTest.kt | 37 | T | JVM/device unit test | JUnit | — | Harness/* | — |
| vault/src/test/java/ItemDatesTest.kt | 39 | T | JVM/device unit test | JUnit | — | Harness/* | — |
| vault/src/test/java/PaddleOcrTest.kt | 73 | T | JVM/device unit test | JUnit | — | Harness/* | — |
| vault/src/test/java/Pdf417Test.kt | 41 | T | JVM/device unit test | JUnit | — | Harness/* | — |
| vault/src/test/java/ScanFrameTest.kt | 41 | T | JVM/device unit test | JUnit | — | Harness/* | — |
| vault/test/engine/IdentityCheckTest.kt | 43 | T | JVM/device unit test | JUnit | — | Harness/* | — |
| vault/test/engine/JoinStepsTest.kt | 43 | T | JVM/device unit test | JUnit | — | Harness/* | — |
| vault/test/engine/RepinTest.kt | 38 | T | JVM/device unit test | JUnit | — | Harness/* | — |
| engine-test/ (27 files) | 9078 | T | protocol/storage suite on the JVM, see §6 | java.net, JCA | most of the core | apple/Harness | desktop tests |

## 3. State machines

Line ranges are section markers in the file. "Sep." = separation from views and platform calls.

| Flow | State type | Transition logic (lines) | Sep. | APP-PROTOCOL precise enough to write once? |
|---|---|---|---|---|
| Top-level navigation | `sealed class Screen` (app/Controller.kt:111–~260) + back stack | Controller 677–897 and throughout (5352 total) | Views clean (ui/ reads `UiState`); not from platform (Handler, Context, Uri) | No. UI behaviour is APP-UI.md prose |
| Pairing / session open | SecureSession objects; `Stage`, `Outcome` (engine/Engine.kt:26–300) | Engine 719–993 (guest, 275); Wire.kt 441 | Good: no Android; sockets and threads inside | Yes: "Opening a session" (324–442) |
| Setup | `Outcome`, private `Role` | Engine 994–1475 (482) + 2577–2716 (140); Emergency.OneDevice; Controller 898–1170 (shared with unlock) | Engine good; Controller mixed | Wire yes (443–598); cancel, retry, UI stages only partly |
| Unlock + link | `Outcome.Unlocked`; Link | Engine 1476–1551 + 2717–2843 (203); Link.kt 567; auto-lock Controller 4559–4656 | Good in engine; lock policy sits in Controller | Yes (599–783); background/idle lock rules partly |
| Add device | `Outcome.Added*`, JoinProgress | Engine 1749–2259 (511); Controller 1171–1228 | Good | Yes (1011–1157, 1529–1553) |
| Rename | `Outcome.Renamed` | Engine 1624–1748 (125) | Good | Yes (958–1010) |
| Automatic sync | AutoSync inner classes (Hosting, GuestRun, LockedHost, DeviceHost, …) | AutoSync.kt 3847 (guest run 494–632, host 643–1373, clients 3405–3847); Controller 465–676 | No Android, but one class with threads, queues, records, code asks and bot asks together | Wire yes (2246–2957); retry timing explicitly differs per platform; threading unspecified |
| Emergency key | `Emergency`, `KeyCheck`, `AloneSetup`; Screen.KeyPicture etc. | Emergency.kt 466; Engine 2260–2576 (317); PictureLink 389; Controller 1229–1293, 2034–2655 | Engine good; Controller large and mixed (Bitmap in state) | Yes for bytes (1186–1553); screen sequence only partly |
| Share (member) | `ShareProgress`, `Outcome.Shared*` | Engine 2844–3232 (389); VaultSession 711–935; Controller 3461–3791 | Good in engine | Yes (1696–2245) |
| Autofill | `FormInfo` (app/Autofill.kt) | Autofill 321, CardFill 166, FillActivity 350, AutofillPolicy 109, AppLinks 161 | Policy separated; parse and datasets tied to AssistStructure | Not in APP-PROTOCOL. APP-UI "Open in app" + SPEC; Android-specific |
| Passkeys | Credential Manager requests | Passkeys.kt 262, WebAuthn 131, Quick | Well split (WebAuthn pure) | SPEC 6.14, not APP-PROTOCOL |
| Agent access | — | **Not on Android** (APP-UI.md:29). Only the owner's side of a bot's ask: AskFirst 130, LoginAskWords 145, AutoSync 2356–3011 (~655), Controller 4891–5212 | Engine part good | Yes (3026–3123) for the ask; rotation is desktop/Mac only |
| Member asks for a code / two-device codes | `MemberAsk`, `MyAsk` (AutoSync 130–190) | AutoSync 1374–2355; Controller 4760–4890 | Good in engine | Yes (2824–3025) |
| Co-signing with a watch | `CosignerState`, `CosignSession`; watch `WatchModel` | Cosigner 484, CosignPhone 370, CosignWatch 111, WatchLink 216; Engine 1552–1623; Controller 2656–2935; WatchModel 234 | Very good (radio, link, secrets are interfaces) | Yes (3303–3528) |
| Get throttle | `GetThrottle.State` | GetThrottle.kt 91 | Excellent (load/save/clock injected) | Yes (APP-UI "Get limit"); identical to Swift |

## 4. Candidates for a shared core, ranked

Ranked by value and ease together. Common risks: (a) on-disk and wire formats must stay byte-identical; (b) `Entry` and friends are uniffi types, so a Blood C ABI needs its own encoding for them; (c) Blood callbacks into the host (C function pointers) and threading are unverified here; (d) each engine file also carries UI strings via `tr()`.

| # | What | Android lines | Apple twin | Boundary | Stays in Kotlin | Risk |
|--:|---|--:|---|---|---|---|
| 1 | List model: search, sort, filter, groups, titles | ListModel 564 | EntryList.swift 662 | entries bytes + query/sort/kind/recents → ordered ids + group headings | rows, sticky headers, dates via locale | Low. Per-keystroke, so marshalling cost; locale case folding and date text may differ |
| 2 | Password CSV import | PasswordImport 257 (+ CodeImport 119) | PasswordImport.swift 258 | CSV bytes + existing entries bytes + now → plan bytes (entries, counts) | file picker, sheet, delete CSV | Very low. Best first pilot; needs random ids from the host or core |
| 3 | Quick tier | Quick 1256 | QuickTier.swift 1240 | (site string, sealed blobs) → logins / new blobs; host callbacks: read/write blob, device-key ECDH | biometrics, Keystore, autofill UI | Medium. Security-critical; key-approval window semantics; needs #4's layout |
| 4 | Device storage layout | Store 3026 | Storage 847 + SharedContainer 620 + LockedInbox 1346 | the existing `DeviceStore` interface is the line: (op, tag, bytes) callbacks + key callback | FileStore 421 (paths, atomic write), Keystore | High value, high risk: migration, crash atomicity, decoy indistinguishability |
| 5 | Unlocked-vault operations | VaultSession 1405 | VaultSession 760 + UnlockedDevice 823 + VaultOps 157 | opaque handle; (command bytes) → (new contents bytes, blobs to write) | listeners, main-thread posting | Medium-high: stateful, locked, shared with link thread |
| 6 | Link + framing state machine | Link 567, BlobPipe 107, Wire 441 (framing part), Json 241 | Link 637, Wire 257 | sans-IO: received frame bytes / tick → frames to send + events | sockets, tailcat/iroh dialing, threads | Medium. Must be turned inside out from blocking code; Json's lax/strict behaviour must match peers |
| 7 | QR session runs (setup, unlock, add, rename, emergency, share) | Engine 3232 | Setup 566, AddDevice 537, Unlock 531, Connection 468, ShareSession 308 | sans-IO per run: event (frame, user answer, timeout) → actions (send, prompt, persist) | sockets, NSD, prompts, Keystore signing callbacks | Very high value, high effort: blocking threads → explicit state machine. Do one run (rename, 125 lines) first |
| 8 | Co-signers | Cosigner 484, CosignPhone 370, CosignWatch 111 (965) | Cosigner 358, CosignPhone 207, CosignWatch 134, CosignOwner 589, CosignLink 323 | frames + radio result → frames + state bytes | BLE, Bluetooth, wrist sensor, Keystore | Low-medium: cleanly interfaced, newest; JCA P-256 moves into the core |
| 9 | Emergency / one-device / restore | Emergency 466 (+ Engine 2260–2576) | EmergencyKey.swift 1199 | keys/passphrase/RGBA bytes → key bytes, new vault bytes, check result | image decode/encode, camera, save-as | Medium: irreversible if wrong |
| 10 | Passkey JSON + autofill policy | WebAuthn 131, AutofillPolicy 109, AppLinks parsing (part of 161) | extension/Swift equivalents, partial | JSON/strings → structured request; result → JSON; (package, domains, words) → site/field kind | AssistStructure, CredentialManager, HTTP | Low. But little Swift duplication (iOS OS does field detection) |
| 11 | Automatic sync | AutoSync 3847 | AutoSync 3678 + LockedInbox, CodeAsks 664, LoginAsks 679 | as #6/#7 | NSD/Bonjour, sockets, lifecycle | Largest duplication and largest risk. Split into records/relay/asks before porting |
| 12 | Scan parsing | CardScan 130 | CardScan.swift 137 | OCR lines → 3 fields | OCR engine (PaddleOCR / Vision) | Very low; line-for-line twin |
| 13 | Get throttle | GetThrottle 91 | GetThrottle.swift 114 | state string + now + found → state string + wait seconds | clock, preference storage | Very low; good ABI smoke test (note state formats differ: text here, JSON on Apple) |
| 14 | Health + breach, items, sharing counts, join progress, identity check | Health 108, Items 65, Sharing 59, JoinProgress 120, IdentityCheck 75 | HealthModel, BreachCheck, Items, Sharing, JoinProgress | small pure calls; HTTP fetch stays | HTTP | Low; mostly already thin over the Rust core |

Note: many of these could equally move into the existing Rust core (already bound on all platforms); Blood has to beat that baseline.

## 5. What cannot move (OS requires Kotlin/Java)

| Area | Files (lines) | Why |
|---|---|---|
| Services, activities, receivers | Autofill 321, CardFill 166, FillActivity 350, Passkeys 262 (provider part), ShareActivity 199, Reminder 145, MainActivity 671, WatchActivity 147, VultiApp 119 | framework subclasses named in the manifest |
| Keys and user check | shared/Keys 317, Biometrics 38, WatchSecrets 72 | AndroidKeyStore, BiometricPrompt are Java APIs |
| Radios, discovery, sensors | NsdAdvertiser 56, NsdAutoSync 147, NsdHubFinder 130, BluetoothLink 191, DeviceRadio 85, Wrist 31, IrohTrial 59 | NsdManager, Bluetooth, SensorManager |
| Camera, images, PDF | QrScanner 129, PhotoCamera 187, PhotoPrep 77, PictureCodec 89, Preview 128, CardOcr 33, ScanFrame 79, PaddleOcr 209 | CameraX, Bitmap, PdfRenderer (OCR inference itself is native and could be called elsewhere) |
| Package identity, storage paths, watch wiring | AppIdentity 32, FileStore 421 (path/permission part), WatchPort 55, WatchModel 234 | Context, PackageManager |
| Views | every category-C file (§1) | Compose |

Controller.kt (5352) is the grey zone: the OS does not require most of it, but it is written around Handler, executors, Uri and Context. Extracting it means a sans-IO app model shared with AppModel.swift (3362) and DesktopModel.kt (5045): the largest triplication (about 13,800 lines) and the least separated, so not a first target.

## 6. engine-test as a parity suite

- What: 27 files; `main` in LoopbackTest.kt takes a sub-suite name (list, auto, carry, records, relay, share, add, rename, pq, two, emergency, prev, one, backup, cosign, health, netlab, tailcat, iroh, bench, …). 1554 lines contain `check(`.
- How: compiles `engine/*.kt` + bindings + tests with `kotlinc` into one jar (run.sh). Real Rust core; `SoftwareIdentity`/`WindowKey` for Keystore, `MemoryStore` for `DeviceStore`, `LocalNet` for discovery, `TestHub` as a scripted Mac, real TCP on loopback; NetLab simulates latency and cuts. CI runs it on Linux x86-64 (.github/workflows/desktop.yml:143–156). CI's command omits libtailcat/iroh and those suites are not in the full run.
- Cross-implementation: `scripts/interop-inbox.sh` runs it against `apple/Harness --interop` over 127.0.0.1 (inbox only). This is the ready-made pattern for Blood vs Kotlin.
- Fit: **good as a black-box suite for wire behaviour** (point the Kotlin devices at a Blood peer, or put a Blood core behind the Kotlin interfaces). **Not** a direct parity suite: it calls Kotlin classes (`Vaults`, `Slot`, `Engine`, `VaultSession`) and often inspects their internals, so a replaced core needs a Kotlin facade with the same API. No golden vectors for the on-disk layout; add them before touching Store/Quick. Desktop's tests (TwoDeviceTest, DesktopLoopbackTest, …) exercise the same engine and add coverage.

## 7. Bugs and inconsistencies (from reading; none reproduced)

| # | Where | Finding |
|--:|---|---|
| 1 | engine/PasswordImport.kt:160,177 | **Keeper import strips leading/trailing spaces from passwords**: `cell()` already `trim()`s, so the later `.trim('\\r','\\n')` does nothing extra. Apple reads the raw column (PasswordImport.swift:176, `cols6`), and APP-UI.md:1616 says "spaces kept". Affects Android and desktop. |
| 2 | engine/PasswordImport.kt:244,254 | Import never sets the Login page; Apple passes the CSV URL (PasswordImport.swift:232,250). SPEC.md 6.20 documents it as "(Apple apps)", so intended or at least recorded, but it is a parity gap to settle before sharing this code. |
| 3 | docs/APP-UI.md:1616 | Says the OTPAuth URI goes into Notes; both ports turn the first readable one into the login's code (only extras go to notes). Stale doc. |
| 4 | engine/Json.kt:209 | `\\u` escapes parsed with `toIntOrNull(16)`, which accepts a sign (`\\u+04a`, `\\u-001`); invalid JSON is accepted here. Minor laxness, a divergence a second decoder would expose. |
| 5 | apple/Shared/Core/CardScan.swift:87 | Comment says an expiry label may be on the line *after*; the code (and Kotlin, app/CardScan.kt) looks at the line *before*. Comment only. |
| 6 | GetThrottle.kt vs GetThrottle.swift | Same rule and constants; persisted form differs (space-separated text vs JSON). Harmless today, matters for a shared core. |
| 7 | APP-PROTOCOL "Coming back after a session ends" | Retry timing is deliberately different (Apple 30 s; Android/desktop 5 s then doubling). A shared sync core has to pick one. |
