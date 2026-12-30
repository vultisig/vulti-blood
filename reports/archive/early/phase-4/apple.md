# Phase 4: the Apple side (apple/, 157 Swift files, 63,190 lines by `wc -l`)

Source: `/Users/dev/Dev/Vulti/worktrees/usage-overflow` (read only). Nothing was built or run.

## Read this first

- **Kotlin is already one copy.** The desktop app compiles `android/vault/src/main/java` (the engine) directly (`desktop/build.gradle.kts:79`). So a shared core removes a two-way duplication (Swift vs Kotlin) for the engine, not three-way. Desktop-only Kotlin (`desktop/.../core`, e.g. `AgentRotations.kt`) is the second copy of the Mac-only features.
- **Category is per file, by dominant content.** B therefore holds much pure logic (for example `QuickTier`, `AutoSync`, `Sharing`); category A is what moves with no untangling.
- **How it was read.** Line counts are exact. Descriptions, categories and API columns come from file headers, declarations, a symbol scan and spot reads, not a line-by-line reading of 63k lines. The "Rust core" column is a mechanical match against `bindings/swift/vulti_ffi.swift`: names = free functions, `.name` = methods (common method names such as `unlock`, `sync`, `save` are left out), capitalised = core types used. Treat it as a lower bound.
- Counterparts: `E:` = `android/vault/src/main/java/com/vulti/engine/` (Android and desktop); `app/`, `ui/` = `android/vault/src/main/java/com/vulti/app[/ui]/`; `watch/` = `android/watch`; `Dk:` = `desktop/src/main/kotlin/com/vulti/desktop/core/`.
- Categories: A pure logic; B logic entangled with platform services; C views; D glue and entry points; T tests and harness.

## 1. Files

### Shared/Core

| File | Lines | Cat | What it does | Platform APIs | Rust core (VultiFFI) | Android / desktop counterpart |
|---|--:|:-:|---|---|---|---|
| AddDevice.swift | 537 | B | Add-device session, host and guest (reshare to 3 ids) | sockets via SecureChannel; VaultStore files | addDeviceFinalize, emergencyDeviceId, normalizeVaultName, ownIdentity, readOffer, reshareFinalize, spareKeyId, .dealing, .deviceId, .epoch, .peerIdentity, .publicShares, .response, .shareFor, .unlockChallenge, .vaultPublicKey, KeyShare, ReshareSession, SecureSession, SessionResponder, Vault, VaultLog, VaultSlot | E:Engine.kt; Dk:SetupHost |
| AgentMCP.swift | 375 | A | MCP JSON-RPC protocol and tool list | none | cleanLabel, secondFactorMethods | desktop agent/AgentMcp.kt, Dk:AgentMcpLocal |
| AgentRotation.swift | 1036 | A | Agent grant + password-rotation state machine | SecRandom, injected SecretStore | changePasswordUrl, cleanLabel, defaultPasswordStyle, generatePassword, loginLabels, normalizeHost, normalizeLoginUrl, passwordHealth, secondFactorMethods, totpCode, totpFromSecret, withNoteLine | Dk:AgentRotations (no Android) |
| Async.swift | 241 | A | OneShot, Mailbox, key-change wait | Swift concurrency | — | coroutines/threads inside E: |
| AutoFillTrace.swift | 24 | B | Debug trace of AutoFill events | App Group caches | — | none |
| AutoSync.swift | 3678 | B | Automatic sync: host, guest, browser, held records, code pieces, scan asks | Network (NWListener/Browser), CryptoKit, files | activityBoxSize, changedSince, isFileBlobId, openDevicePackage, openSharePackage, readOffer, runningGrants, sealDevicePackage, sealLoginGrant, sealUnsyncedNote, totpCode, .codePieces, .deltaFor, .deltaPartsFor, .deviceId, .peerIdentity, .publicKey, .response, .version, SessionInitiator, SessionResponder, Vault, VaultLog | E:AutoSync.kt, E:Store.kt |
| Backup.swift | 184 | B | Encrypted backup, restore, CSV export | files | backupHeaderLength, backupPreambleLength, fileBlobId, loginsCsv, .backupHeader | E:Backup.kt |
| BlobStore.swift | 127 | B | Encrypted blob directory, file open/seal | FileManager | folderPath, isFileBlobId, maxFileSize, openFile, sealFile | E:Store.kt (BlobStore) |
| BreachCheck.swift | 68 | B | HIBP range fetch | URLSession | — | E:Health.kt |
| BrowserBridge.swift | 682 | B | Browser request handling (lines 186-413), setup-QR read, native framing, peer signature check, socket server | AF_UNIX, Security code signing, CoreImage | parseOtpauth, totpCode, totpFromSecret | Dk:BrowserBridge, LocalSocket, WindowsCaller |
| CardScan.swift | 137 | A | OCR lines to card number/expiry/name | none | — | android app/CardScan.kt |
| Clipboard.swift | 32 | D | Copy to pasteboard | NSPasteboard/UIPasteboard | — | android app, Dk:platform |
| CodeAsks.swift | 664 | A | Member asks owner for a 2FA code: both sides | SHA-256 | totpCode | E:AutoSync.kt, E:Link.kt |
| Connection.swift | 468 | B | Byte stream, framed connection, secure channel | Network, os log | SecureSession | E:Wire.kt |
| Connections.swift | 131 | A | Registry of open sessions | none | — | E:Connections.kt |
| CosignLink.swift | 323 | A | Byte streams over watch messages; nearby-check protocols | none (protocols) | SecureSession | E:WatchLink.kt |
| CosignOwner.swift | 589 | B | Owner side of co-signers | roster files, SHA-256 | enrollPart, newEnrollSeed, nextCosignerId, sealEnrollPart, shareWithCosigner, totpJoin, .cosignProof, .cosignProofOk, .cosignerPieces, .deviceId, .epoch, .partialUnlock, .peerIdentity, .publicShares, .unlockChallenge, .vaultPublicKey, KeyShare, UnlockedVault, Vault | E:Cosigner.kt |
| CosignPhone.swift | 207 | A | Phone session with watch co-signer | SHA-256 only | .codePieces, .epoch, .peerIdentity, UnlockedVault | E:CosignPhone.kt |
| CosignWatch.swift | 134 | A | Watch co-signer driver | none | readOffer, splitQr, .peerIdentity, .response, SessionResponder | E:CosignWatch.kt |
| Cosigner.swift | 358 | B | Co-signer state, join, serve | SecretStore, CryptoKit | cosignUnlock, cosignerFirstId, cosignerLastId, enrollCosigner, openEnrollPart, readOffer, splitQr, .deviceId, .epoch, .peerIdentity, .response, .vaultPublicKey, KeyShare, SecureSession, SessionResponder | E:Cosigner.kt |
| CredentialExchange.swift | 99 | B | Apple credential-exchange import | AuthenticationServices | — | none |
| DeviceKeys.swift | 165 | B | Secure Enclave quick key and user checks | SecureEnclave, LAContext | — | android app/Biometrics.kt, FileStore.kt; Dk:platform |
| DroppedFiles.swift | 53 | B | Expand dropped folders into files | FileManager | — | Dk:DroppedFiles |
| EmergencyKey.swift | 1199 | B | Emergency key export/open, picture link, recovery sessions | CoreGraphics, channels, VaultStore | addDeviceFinalize, decoyEmergencyCode, decoyEmergencyKey, decoyEntry, emergencyDecoySealed, emergencyDeviceId, emergencyFinalize, emergencyMembers, isEmergencyKey, minPassphraseLength, newKeysFinalize, normalizeVaultName, ownIdentity, reshareFinalize, restoreUnlock, sealEmergencyCode, sealEmergencyKey, spareKeyId, .createDecoy, .dealing, .decoy, .deltaFor, .deviceId, .epoch, .fromPicture, .isHidden, .isKeyOf, .openBackup, .partialUnlock, .peerIdentity, .publicShares, .sealEntry, .shareFor, .unlockChallenge, .vaultPublicKey, .withSealedKey, EmergencyKey, HiddenPicture, KeyShare, ReshareSession, UnlockedVault, Vault, VaultLog, VaultSlot | E:Emergency.kt, E:PictureLink.kt, Dk:EmergencyKeys, KeyLink |
| EntryList.swift | 662 | A | Search, sort, filters, grouping, file tree, entry build/edit, date text | Foundation formatters | cleanAltHosts, folderPath, itemSearchText, labelMenu, loginLabelName, loginLabels, normalizeHost, normalizeLoginUrl, withPasswordHistory | E:ListModel.kt |
| ExtensionPiece.swift | 85 | B | AutoFill extension sends a code piece itself | dials over tailcat/iroh | — | none |
| GetThrottle.swift | 114 | A | Token-bucket limit on locked lookups | boot clock, injected SecretStore | — | E:GetThrottle.kt |
| Haptics.swift | 36 | D | Haptic feedback | UIKit | — | android app |
| HealthModel.swift | 163 | B | Health report model + breach plan | Combine, UserDefaults | breachPrefixes, passwordHealth | E:Health.kt |
| HostLocator.swift | 274 | B | Find hosts (Bonjour) and connect | Network | SecureSession | android app/NsdHubFinder; Dk:Mdns |
| HostServer.swift | 244 | B | TCP listener + QR offers | Network/Bonjour | qrWithTailcat, qrWithVault, readOffer, .peerIdentity, SessionInitiator | E:Engine.kt, NsdAdvertiser; Dk:GuestHost, Mdns |
| Identity.swift | 563 | B | Keychain, device identity key, pins, names | Keychain, SecureEnclave, CryptoKit | newPqIdentitySeed, ownIdentity | E:Store.kt (Pins), E:IdentityCheck.kt |
| Iroh.swift | 413 | B | Iroh endpoint and stream | C FFI CVultiNet, UserDefaults | — | E:Iroh.kt |
| ItemScan.swift | 275 | B | Card/ID scan and photo-attach | Vision, ImageIO, AVFoundation | idFromBarcode, idFromPrintedText, idFromText, itemPhotoLabel, itemPhotos, itemWithPhotos | android app/IdScan, CardOcr, PaddleOcr |
| Items.swift | 95 | A | Typed-item building, item dates | none | folderPath, itemKinds, itemTitle | E:Items.kt, app/ItemDates.kt |
| JoinProgress.swift | 141 | A | Who has joined a pairing run | none | — | E:JoinProgress.kt |
| Link.swift | 637 | B | Open link: summary/delta/ping/blobs | channel I/O, timers, files | deltaChanges, fileBlobId, isFileBlobId, maxBlobSize, sketchFingerprint, .fingerprint, .peerIdentity, .sketch | E:Link.kt |
| LockedInbox.swift | 1346 | B | Locked devices relay saves; blob pieces; locked sync host | Network, files, CryptoKit | acceptedEntryId, fileBlobId, isFileBlobId, maxBlobSize, sealUnsyncedNote, .peerIdentity | E:AutoSync.kt, Store.kt, BlobPipe.kt |
| LoginAsks.swift | 679 | A | Bot asks for logins (owner side) | none | grantItem, sealLoginGrant | E:AskFirst.kt, LoginAskWords.kt |
| MacShared.swift | 93 | B | Mac app/extension shared container, migration | App Group, UserDefaults | — | none |
| PasskeyList.swift | 165 | B | Passkey identities, register, assert for OS | AuthenticationServices | passkeyAssert, passkeyIdentities, passkeyRegister | E:WebAuthn.kt, app/Passkeys.kt |
| PasswordImport.swift | 258 | A | CSV parse and import plan | none | totpFromSecret | E:PasswordImport.kt |
| Photos.swift | 131 | B | Re-encode photos without metadata | ImageIO, CoreGraphics | maxFileSize | E:PhotoClean.kt, app/PhotoPrep; Dk:Photos |
| PictureCodec.swift | 99 | B | RGBA to/from PNG/JPEG/HEIC | ImageIO | — | app/PictureCodec.kt |
| QuickTier.swift | 1240 | B | Locked Get/Add/passkeys, quick-store rebuild, site helpers (1136-1216) | files, device key, LAContext grant | itemTitle, itemWithPhotos, normalizeHost, openUnsyncedNote, passkeyCreate, quickFindInEntriesRanked, sealUnsyncedNote, sshOpenShare, totpCode, totpJoin, .hasSigningRoot, .publicKey, .rebuildRanked, .rebuildWith, .sshSealedShare, .upsert, .upsertEdit, KeyShare, QuickKeyMemo, QuickStore, SshShare, UnlockedVault | E:Quick.kt |
| Refresh.swift | 71 | A | Re-pin a changed ML-DSA key | none | .fingerprint | E:Repin.kt |
| Setup.swift | 566 | B | Setup (pair) session, 1/2/3 devices | channels, VaultStore | createVaultUnlocked, decoyEntry, emergencyDeviceId, normalizeVaultName, ownIdentity, readOffer, spareKeyId, .createDecoy, .dealing, .deviceId, .epoch, .finalize, .oneDevice, .partialUnlock, .peerIdentity, .response, .sealEntry, .shareFor, .twoDevices, .unlockChallenge, .vaultPublicKey, .withSealedKey, HiddenPicture, KeyShare, SecureSession, SessionInitiator, SessionResponder, SetupSession, UnlockedVault, Vault, VaultLog, VaultSlot | E:Engine.kt; Dk:SetupHost |
| ShareSession.swift | 308 | B | `share` session host/guest | channels | isFileBlobId, openSharePackage, readOffer, .peerIdentity, .response, SessionResponder | E:Engine.kt, ShareProgress.kt |
| SharedContainer.swift | 620 | B | Main vault's files shared with extensions | FileManager, App Group, Darwin notifications | acceptedEntryId, acceptedSaveId, openUnsyncedNote, sealUnsyncedNote, .sealEntry, ActivityBox, Vault | E:Store.kt |
| SharedFolder.swift | 482 | B | Mac-accounts shared folder | POSIX ownership, files | fileBlobId, isFileBlobId, maxBlobSize, openSharePackage | Dk:SharedFolder |
| Sharing.swift | 504 | B | Share state ops (ShareOps 8-235, pure), membership files | files, SHA-256 | memberLogins, memberShare, normalizeHost, openFile, openSharePackage, sealSharePackage, shareKinds, shareableKinds, sharedBlobs, sharedDigest, sharedEntry, sharedIds, sharedLogins, .finalize, Vault | E:Sharing.kt, Store.kt |
| SshAgent.swift | 388 | B | SSH agent socket, device keys | SecureEnclave, AF_UNIX, LAContext | itemTitle, sshAgentBodyLength, sshAgentFailure, sshAgentIdentities, sshAgentRequest, sshAgentSignature, sshDescribe, sshDeviceKey, sshKeyBlob, sshKeyIdField, sshSignerField, sshSignerTwo | none |
| SshAsks.swift | 286 | A | Two-device SSH signing asks | none | sshDescribe, .commitment, .deviceId, SshShare, SshSignSession | none (not built) |
| Storage.swift | 847 | B | Vault store: slots, secrets, decoy | Keychain via SecretStore, files | decoyVaultSlot, emergencyDeviceId, normalizeVaultName, .decoy, .derive, .deviceId, .epoch, .isOneDevice, .vaultPublicKey, KeyShare, Vault, VaultLog, VaultSlot | E:Store.kt; Dk:DesktopStore |
| Tailcat.swift | 1148 | B | tailcat/iroh node, dialling, streams | C FFI, Network, URLSession | — | E:Tailcat.kt |
| Tailnet.swift | 101 | B | Tailscale addresses | Network, getifaddrs | — | E:Tailnet.kt |
| TotpWire.swift | 35 | A | TOTP in messages | none | — | E:Wire.kt |
| Unlock.swift | 531 | B | Unlock, rename sessions, failure text | channels, VaultStore | normalizeVaultName, ownIdentity, readOffer, .deltaPartsFor, .epoch, .partialUnlock, .peerIdentity, .publicShares, .response, .unlockChallenge, KeyShare, SessionResponder, UnlockedVault, Vault, VaultLog, VaultSlot | E:Engine.kt; Dk:RenameHost |
| UnlockedDevice.swift | 823 | B | Everything an unlocked device runs | VaultStore, QuickTier, timers | activityEvent, deviceEntry, entryUsage, recentEntry, usageLine, usesEntry, .clear, .codePieces, .epoch, .rebuild, QuickKeyMemo, UnlockedVault | E:VaultSession.kt, Dk:DesktopModel |
| UnsyncedReminder.swift | 121 | B | Daily 10:00 reminder | UserNotifications | — | app/Reminder.kt; Dk:Reminder |
| VaultOps.swift | 157 | A | Entry ops and decoy mirroring | none | decoyEntry, deviceEntry, .createDecoy, .keepDecoyActivity, .mirror, .openDecoy, .sealEntry, .setActivityDecoy, ActivityBox, UnlockedVault, Vault | E:VaultSession.kt |
| VaultSession.swift | 760 | B | Actor owning the unlocked vault and log | VaultStore persistence | activityEvent, normalizeHost, setMemberShare, shareMemberSaves, shareOwnChoice, shareStatusEntry, .acceptedIdOf, .addActivity, .deltaFor, .deltaPartsFor, .deltaPartsForSketch, .memberSaveAllowed, .openActivityBox, .openBackup, .sealEntry, .version, ActivityBox, UnlockedVault, VaultLog | E:VaultSession.kt |
| WifiScan.swift | 28 | A | Wi-Fi QR to form fields | none | wifiFromQr | app/ui/WifiScan.kt |
| Wire.swift | 257 | A | Framing, JSON accessors, errors | none | packDelta, packSummary, unpackSync | E:Wire.kt, E:Json.kt |
| Words.swift | 178 | B | Translation lookup from bundle JSON | Bundle files | — | E:Words.kt |

### Shared/UI and Shared/Extension

| File | Lines | Cat | What it does | Platform APIs | Rust core (VultiFFI) | Android / desktop counterpart |
|---|--:|:-:|---|---|---|---|
| UI/AgentViews.swift | 125 | C | Agent access sheet and banner | SwiftUI | — | desktop ui/Agent.kt |
| UI/AppModel.swift | 3362 | B | App view model: screen state and every flow | Combine, UIKit, Network path, files | activityEvent, activityLine, cleanLabel, isCodeTransfer, isEmergencyKey, maxFileSize, normalizeVaultName, ownIdentity, parseCodeExport, parseCodeTransfer, parseOtpauth, passkeyFolds, planCodeImport, readOffer, shareableKinds, splitQr, sshAuthorizedKey, sshKeyBlob, sshKeyIdField, sshSignerField, sshSignerTwo, totpFixedValue, .epoch, .findWithFiles, .hasEmergencyKey, .hasSigningRoot, .partialUnlock, .publicKey, .publicShares, .sshNewKey, .unlockChallenge, EmergencyKey, HiddenPicture, KeyShare, UnlockedVault, Vault | app/Controller.kt, ui/Model.kt; Dk:DesktopModel |
| UI/AutoSyncModel.swift | 280 | B | When to host/browse; reconnect loops | Network | .publicKey | Controller.kt; Dk:DesktopModel |
| UI/BackupViews.swift | 313 | C | Backup/export settings | SwiftUI, FileDocument | — | app/ui/Export.kt |
| UI/BrowserExtensionViews.swift | 203 | C | Browser extension settings | SwiftUI, AppKit, SafariServices | — | desktop ui/Settings.kt |
| UI/CodeLinkViews.swift | 110 | C | otpauth link sheet | SwiftUI | — | app/ui |
| UI/Common.swift | 574 | C | Shared widgets, styles, QR image | SwiftUI, CoreImage | qrLink | ui/Theme, Lattice, QrArt |
| UI/CosignerModel.swift | 230 | B | Co-signer flows in the model | WatchPort | .epoch, UnlockedVault, Vault | Controller.kt |
| UI/EmergencyModel.swift | 999 | B | Emergency/restore/replace flows in the model | CoreGraphics, CoreImage | emergencyGalleryCount, emergencyGalleryPicture, emergencyGalleryStyle, isEmergencyKey, normalizeVaultName, .decoy, .epoch, .partialUnlock, .unlockChallenge, EmergencyKey, HiddenPicture, KeyShare | Controller.kt |
| UI/EmergencyViews.swift | 1064 | C | Emergency screens | SwiftUI, PhotosUI | Vault | app/ui/Screens; desktop ui/Key |
| UI/FileViews.swift | 333 | C | File form, detail, preview | SwiftUI, QuickLook, PDFKit | — | ui/FileExplorer |
| UI/HealthViews.swift | 487 | C | Password health screens | SwiftUI | openSiteUrl | ui/HealthScreens, desktop Health |
| UI/HelpViews.swift | 1138 | C | Help drawings and docs pages | SwiftUI, URLSession | Vault | ui/Help, HelpScreens, E:HelpPages |
| UI/ImportViews.swift | 316 | C | Import sheets | SwiftUI | — | ui/CodeImportScreen |
| UI/InboxViews.swift | 231 | C | Inbox | SwiftUI | — | ui/Inbox |
| UI/ItemViews.swift | 981 | C | Item forms and detail | SwiftUI, AppKit, ImageIO | sshKeyIdField, sshSignerField, sshSignerTwo, wifiQr | ui/EntryScreens |
| UI/LoginAskViews.swift | 193 | C | Bot ask sheets | SwiftUI | — | ui/LoginAskScreens |
| UI/LostDeviceViews.swift | 98 | C | Lost-device card | SwiftUI | unseenDevices | ui/Screens |
| UI/NoteEditor.swift | 1407 | C | Markdown note editor (NoteMarkdown 45-410 is logic) | TextKit, AppKit, UIKit | — | notes/NoteEditor.kt; desktop NoteScreen |
| UI/PhotoViews.swift | 605 | C | Camera, picker, gallery | AVFoundation, PhotosUI | — | ui/Gallery, PhotoCamera |
| UI/RootView.swift | 2248 | C | Root and locked screens | SwiftUI | codeFromLink, normalizeVaultName, sshFingerprint, totpCode, wifiQr, Vault | ui/Screens; desktop Locked |
| UI/SharingModel.swift | 446 | B | Sharing in the model | files via SharedContainer | .publicKey | Controller.kt |
| UI/UnsyncedViews.swift | 82 | C | Unsynced line | SwiftUI | — | ui/Screens |
| UI/VaultViews.swift | 2668 | C | Vault list, detail, forms, settings | SwiftUI | activityMaxShown, cleanLabel, generatePassword, openSiteUrl, parseOtpauth, passwordStrength, pendingPassword, secondFactorLabel, secondFactorMethods, totpCode, totpFromSecret | ui/VaultList, EntryScreens, SettingsScreens; desktop Vault |
| Extension/QuickViews.swift | 333 | C | Extensions' Get list and locked Add | SwiftUI, App Group | defaultPasswordStyle, generatePassword | app/ShareActivity, FillActivity |

### Targets

| File | Lines | Cat | What it does | Platform APIs | Rust core (VultiFFI) | Android / desktop counterpart |
|---|--:|:-:|---|---|---|---|
| Mac/AgentService.swift | 60 | D | Wires MCP socket to AgentRotations | AppKit, socket | — | Dk:AgentMcpLocal |
| Mac/BrowserService.swift | 446 | B | Installs manifests, runs sockets, model actions | files, App Group, AppKit | normalizeHost, .findWithFiles | Dk:BrowserBridge |
| Mac/ExtensionInstall.swift | 119 | B | Writes the unpacked extension folder | FileManager, AppKit | — | Dk:DesktopModel/platform |
| Mac/QRScanner.swift | 175 | C | Mac camera QR | AVFoundation, Vision | — | Dk:QrCodes |
| Mac/SshAgentService.swift | 88 | B | SSH agent on/off, login item, Touch ID signing | ServiceManagement, AppKit | sshDeviceSignature | none |
| Mac/VultiMacApp.swift | 222 | D | Mac app entry, menu bar, lock events | SwiftUI, AppKit notifications | — | desktop Main.kt |
| Phone/PhoneWatch.swift | 12 | D | WatchPort implementation | WatchConnectivity (via SystemLink) | — | app/WatchPort.kt |
| Phone/QRScanner.swift | 200 | C | Phone camera QR | AVFoundation, PhotosUI | — | app/QrScanner.kt |
| Phone/VultiPhoneApp.swift | 116 | D | iPhone entry, background lock | UIKit background task | — | app/MainActivity, VultiApp |
| Phone/WifiJoin.swift | 26 | D | Join Wi-Fi | NetworkExtension | — | app |
| Watch/VultiWatchApp.swift | 17 | D | Watch entry | SwiftUI | — | watch/WatchActivity |
| Watch/WatchHome.swift | 125 | C | Watch screen | SwiftUI | — | watch/WatchActivity |
| Watch/WatchModel.swift | 217 | B | Watch state, passcode, engine driving | LocalAuthentication, WatchKit, UserDefaults | — | watch/WatchModel.kt |
| PhoneWatch/DeviceRadio.swift | 181 | B | UWB / BLE nearby check | NearbyInteraction, CoreBluetooth | — | watch/Wrist.kt |
| PhoneWatch/SystemLink.swift | 77 | B | WatchConnectivity transport | WatchConnectivity | — | watch/Wrist.kt |
| AutoFill/CredentialProviderViewController.swift | 400 | B | iOS credential provider flows + 2 views | AuthenticationServices | .passkeys | app/Autofill, FillActivity, Passkeys |
| MacAutoFill/CredentialProviderViewController.swift | 608 | C | Mac credential provider (17-228 logic, rest views) | AuthenticationServices, SwiftUI | .passkeys | none (browser extension) |
| SafariExtension/SafariWebExtensionHandler.swift | 136 | D | Relays Safari messages to app socket | SafariServices, AF_UNIX | — | none |
| ShareAction/ShareViewController.swift | 250 | C | Share sheet Get / New login | UIKit, SwiftUI | — | app/ShareActivity |
| NativeHost/main.swift | 137 | D | Chrome native-messaging relay | stdio, AF_UNIX, Process | — | desktop (crates/vulti-host) |
| MCP/main.swift | 199 | D | MCP stdio relay | stdio, AF_UNIX, Process | — | desktop agent/AgentMain |

### Harness (all category T; compiles Shared/Core only)

| Group | Files | Lines |
|---|---|--:|
| Support, main, NetLab (runner, fakes, network lab) | NetLab, Support, main | 1200 |
| Sync, links, transports | AutoSyncTest, BehindTest, FetchTest, InteropTest, IrohTest, LockedDropTest, LockedInboxTest, NetLabTest, OneDeviceTest, RefreshTest, TailcatTest, TwoDeviceTest, UnsyncedTest | 3741 |
| Setup, unlock, devices, emergency, vaults, co-signers, watch | AddDeviceTest, BackupTest, CosignerTest, EmergencyTest, IdentityTest, JoinStepsTest, RenamedAppTest, SetupTest, UnlockTest, VaultsTest, WatchTest | 2638 |
| Agent, browser, SSH, AutoFill, sharing, asks | AgentTest, BrowserRelayTest, DecoyTest, FillTest, LoginAsksTest, ShareTest, SshAgentTest | 2954 |
| Items, lists, files, scans, import, health, activity | ActivityTest, CardScanTest, FilesTest, HealthTest, HistoryPhotoTest, IdScanTest, ImportTest, ItemsTest, ListTest, LongListTest, RecordsTest, WifiScanTest | 2585 |

## 2. Totals

| Category | Lines | % of all | % without tests |
|---|--:|--:|--:|
| A pure logic | 6,031 | 9.5 | 12.0 |
| B entangled logic | 28,181 | 44.6 | 56.3 |
| C views | 14,867 | 23.5 | 29.7 |
| D glue | 993 | 1.6 | 2.0 |
| T harness | 13,118 | 20.8 | n/a |
| **Total** | **63,190** | 100 | (50,072 non-test) |

So about 34,200 lines (68% of non-test Swift) are logic (A+B), and 6,000 of them are pure as they stand.

## 3. State machines

"Engine" = UI-free code in Shared/Core. "Model" = the `AppModel` / `EmergencyModel` part that turns engine callbacks into `AppModel.Screen` (about 37 cases, `AppModel.swift` from line 76). Model line ranges are between `// MARK`s. "Protocol doc" = `docs/APP-PROTOCOL.md`.

| Machine | State type and transitions | Lines | Separation from views / platform | Specified well enough to implement once? |
|---|---|---|---|---|
| Setup | `SetupHost`/`SetupGuest` (`Setup.swift`), straight-line async; model 1339-1666 | 566 + 328 | Views: clean (hooks). Platform: via `HostServer`, `SecureChannel`, `VaultStore` | Yes (lines 443-598), message by message |
| Pairing / session open | `HostServer`, `HostLocator`, `Connection`, `Wire`; crypto in Rust (`SessionInitiator/Responder`) | 244+274+468+257 | Views: clean. Platform: Network.framework, but `ByteStream` protocol (`Connection.swift:8`) is a clean seam | Yes for frames and handshake (324-442); transports are platform work |
| Unlock | `UnlockHost`/`UnlockGuest.Answer` (`Unlock.swift` 8-294, 381-531); model 1667-2120 | ~440 + 454 | Engine clean; the model also holds auto-lock, idle and screen choice | Yes (599-783) |
| Add device | `AddDeviceHost/Guest` (`AddDevice.swift`); with key `EmergencyKey.swift` 972-1091; model 3271-3338 | 537 + 120 + 68 | Clean | Yes (1011-1157, 1529-1553) |
| Rename | `RenameHost` (`Unlock.swift` 295-380); model 3198-3270 | 86 + 73 | Clean | Yes (958-1010) |
| Refresh key | `Repin` (`Refresh.swift`), `screen == .refreshAsk` | 71 | Clean, pure | Yes (1158-1185) |
| Sync (link + automatic) | `Link`, `AutoSyncHost/Guest/Dialer/Browser`, `LockedInboxSync`; `AutoSyncModel` | 637+3678+1346+280 | Views: clean. Platform: **tangled** (`NWListener`, tasks, locks, files, in-process singletons such as `CodePieces.shared`) | Messages and rules yes (599-741, 2246-3302); timers, queues and concurrency are only partly fixed by the text, so the two implementations are the real reference |
| Emergency key | `EmergencyExport/Host/Guest`, `OneDeviceKeys`, `RestoreOnNewDevice`; `OneKeyStep`; model `EmergencyModel.swift` | 1199 + 999 | **Weakest**: many screen-to-screen transitions live only in the model | Ceremony yes (1186-1553); screen order is in APP-UI.md, not the protocol |
| Sharing | `ShareOps`, `ShareHost/Guest`, `MemberOps`, `SharedFolder`; `SharingModel` | 504+308+482+446 | State ops pure; files and channels mixed in | Yes (1696-2245) |
| Co-signers | `Cosigner*`, `CosignLink`; `CosignerState`; `CosignerModel` | 358+589+207+134+323+230 | Good: `MessageLink`, `NearRadio`, `CosignConditions` protocols | Yes (3303-3528) |
| Code / login / SSH asks | `CodeAsks.State`, `LoginAsks.Step`, `SshAsks` | 664+679+286 | Good: no platform API; process singletons | Yes (2919-3123, 3207-3245) |
| Autofill / locked Get | `QuickTier` actor, `GetThrottle`, `PasskeyList`, the two credential providers, `QuickViews` | 1240+114+165+400+608+333 | `QuickTier` is view-free but owns files and the LAContext grant | **Not in APP-PROTOCOL.md**; SPEC.md 6.7, 6.13 |
| Agent access | `AgentRotations` actor (`Rotation.State`: started, armed, filled, committed, aborted, done; `Grant`), `AgentMCP`, `AgentService`; model 450-583 | 1036+375+60+134 | **Very good**: injected session, approve, clock, secret store, changed | **Not in APP-PROTOCOL.md**; SPEC.md 6.22 |
| Browser extension | `BrowserRequests` (`BrowserBridge.swift` 186-413), `BrowserActions` protocol | 228 (+446 service) | Good: JSON in, JSON out | Not in APP-PROTOCOL.md; SPEC.md 8.4 |
| Auto-lock | `AppModel.midFlow` (237), `checkIdle` (2131-2143), `backgrounded` (2147-2162) | ~40 | Buried in the model | APP-UI.md only; the two apps differ (section 6) |

## 4. What to move first

"Risk" covers the port and the boundary. A Blood core exports C functions only, so every boundary below is bytes in, bytes out (JSON is what the wire already uses), with a hand-written wrapper in Swift and JNI/FFM glue for Kotlin.

| # | Candidate (Swift lines ; Kotlin counterpart) | Boundary | Stays in Swift | Risk |
|--:|---|---|---|---|
| 1 | CSV import: `PasswordImport.swift` 258 ; `PasswordImport.kt` 257 | `plan(csv, existing[], now, ids) -> {entries[], duplicates, repeated, unusable}` or error code | file picker, sheet, error words, delete-file offer | **Low**. The Kotlin file is a line port and has already drifted (login page). The core already has `csv.rs` for export |
| 2 | List model: `EntryList.swift` 662, `Items.swift` 95 ; `ListModel.kt` 564, `Items.kt` 65 | `view(entries[], query, sort, filter, factor, used{}) -> {rows/sections as ids, counts, labels}`; entry `new`/`edit` | date and size formatting, translated words, views | Low-medium. Already drifted (two bugs in section 6). Passing a whole vault per keystroke needs a handle; Unicode folding must be defined |
| 3 | Agent: `AgentRotation.swift` 1036, `AgentMCP.swift` 375 ; `Dk:AgentRotations` 769, `AgentMcpLocal` 325 | `request(line) -> line`; effects out: ask approval, read/save entry, fill; events in: approval, filled, lock, clock | approval sheet, banner, socket, keychain persistence | Medium. Cleanest seams in the tree, but security-critical and only Mac + desktop use it |
| 4 | Framing and messages: `Wire.swift` 257, `TotpWire.swift` 35 ; `Wire.kt` 441, `Json.kt` 241 | `encode(message) -> frame`; `decode(bytes) -> message` | sockets | **Low**, and it is the base for 5-8. Needs a JSON codec in Blood; fuzzable |
| 5 | Asks: `CodeAsks.swift` 664, `LoginAsks.swift` 679, `SshAsks.swift` 286 ; `AskFirst.kt` 130 and parts of `AutoSync.kt`, `Link.kt` (SSH asks: none) | `on_message(peer, msg, now) -> {replies, ui events, next deadline}` | notifications of UI, user checks, peer channel objects | Medium. Timers and weak peer references must become explicit ids and deadlines |
| 6 | Session engines: `Setup` 566, `Unlock` 531, `AddDevice` 537, `ShareSession` 308 ; `Engine.kt` 3232 (+ `Dk:SetupHost`, `RenameHost`) | `step(session, event bytes) -> {frames out, UI event, persist blob}` | transport, keychain/SEP signing callbacks, storage writes | High value, **high risk**: straight-line async must be rewritten as step machines; identity signing calls back into the Secure Enclave mid-handshake |
| 7 | The open link: `Link.swift` 637 ; `Link.kt` 567 | `on(msg \| tick \| local change) -> {send[], want blobs[], lost}` | the stream, timers, blob files | Medium. Best-specified part of sync; do before 9 |
| 8 | Relay records: `LockedInbox.swift` 20-233 (214) and the list rules in `SharedContainer`/`AutoSync` ; `Store.kt` 513-700 (`NewsTag`, `Relay*`, `KeptMember`) | `merge(lists json, incoming json, now) -> lists json` | files, App Group, locks | Low-medium. Cross-platform format, so drift breaks interop |
| 9 | Browser requests: `BrowserBridge.swift` 186-413 (228) ; `Dk:BrowserBridge` 443 | `handle(request json) -> reply json`, actions as effects | socket, peer signature check, image QR read | Low. Sits next to `crates/vulti-host` |
| 10 | Scan text: `CardScan.swift` 137, `ItemDates` (`Items.swift` 55-95) ; `app/CardScan.kt`, `ItemDates.kt` | `read(lines[]) -> {name, number, expiry}` | Vision, camera | **Low**. Small, ideal pilot; word lists are identical today |
| 11 | Share state: `Sharing.swift` `ShareOps` 8-235 and `Membership` ; `Sharing.kt` 59, `Store.kt` 311-376 | `(state json, operation) -> state json`; `package(vault, state, member)` | files, keys | Medium. Already mostly core calls |
| 12 | Co-signers: `Cosigner` 358, `CosignLink` 323, `CosignPhone` 207, `CosignWatch` 134 ; `Cosigner.kt` 484, `WatchLink.kt` 216, `CosignPhone.kt` 370, `CosignWatch.kt` 111 | `handle(msg, state, near, foreground) -> reply` | WatchConnectivity, UWB/BLE, passcode, watch UI | Medium. The **watch** must link the Blood build too |
| 13 | Get limit: `GetThrottle.swift` 114 ; `GetThrottle.kt` 91 | `check/record(state bytes, boot seconds) -> (state, wait)` | keychain, boot clock | Very low; too small to pay for alone |
| 14 | Automatic sync and relay sessions: `AutoSync` 3678 + `LockedInbox` 1346 ; `AutoSync.kt` 3847 + `Store.kt` | as 6 and 7 | Bonjour, sockets, tailcat/iroh, files | Largest prize (~5,000 lines) and **highest risk**. Only after 4, 7, 8 |

Emergency (`EmergencyKey.swift` 1199, `Emergency.kt` 466 + `Engine.kt`) belongs with 6 and should go after setup and unlock.

## 5. What cannot move (the OS wants Swift, or a system-language shim)

| What | Files | Lines |
|---|---|--:|
| All views | category C (includes `MacAutoFill` controller 608, and the `NoteMarkdown` logic at `NoteEditor.swift` 45-410, which could move) | 14,867 |
| App and extension entry points, relays | category D (`NativeHost`, `MCP` could be Rust or Blood: they are plain POSIX relays, 336 lines) | 993 |
| AutoFill provider (iOS) | `AutoFill/CredentialProviderViewController.swift` | 400 |
| Passkey list and credential exchange | `PasskeyList` 165, `CredentialExchange` 99 | 264 |
| Keychain, Secure Enclave, LocalAuthentication | `DeviceKeys` 165; platform parts of `Identity` 563 and `SshAgent` 388 (whole files: 1,116) | 1,116 |
| Watch link and radios | `SystemLink` 77, `DeviceRadio` 181, `PhoneWatch` 12, `WatchModel` 217 | 487 |
| Camera, Vision, ImageIO | `ItemScan` 275, `Photos` 131, `PictureCodec` 99 (both QR scanners are in C) | 505 |
| Bonjour / Network.framework | `HostServer` 244, `HostLocator` 274, `NWStream` in `Connection` (lines 48-99) | 518 + 52 |
| Notifications, login item, haptics, clipboard | `UnsyncedReminder` 121, `SshAgentService` 88, `Haptics` 36, `Clipboard` 32 (last two are in D) | 209 + 68 |
| App view models | `AppModel` 3362 and the other four `*Model.swift` files (1,955): `ObservableObject` glue stays; much of the flow logic inside could move | 5,317 |

Rows overlap with the totals above and with each other's categories; do not add them up.

## 6. Bugs and inconsistencies seen (from reading; none reproduced)

| # | Finding | Where |
|--:|---|---|
| 1 | **The 2FA filter differs.** Docs and Apple include a login whose only second factor is "Other two-factor" (SMS, email...). Android and desktop count only logins with a Vulti code | `docs/APP-UI.md:1002-1003`; `apple/Shared/Core/EntryList.swift:55`; `android/.../engine/ListModel.kt:64` |
| 2 | **Search differs.** Apple matches any entry's notes and the 2FA address or number (any spacing), as the docs say for the latter. Android/desktop match notes for items only, and never the 2FA detail | `docs/APP-UI.md:1014-1015`; `EntryList.swift:198-202`; `ListModel.kt:141-144` |
| 3 | **Auto-lock ignores a bot's login ask on Apple.** `midFlow` counts `codeAsk` and `memberAsk` but not `loginAsk`, so idle lock and iPhone background lock go ahead under the sheet. Android counts `Screen.LoginAsk`. (`keepsAwake`, line 546, does include it, which suggests an omission) | `apple/Shared/UI/AppModel.swift:237-243`; `android/.../app/Controller.kt:2423` |
| 4 | CSV import keeps a row's login page on Apple only. SPEC.md says "(Apple apps)", so it is documented, but it is a parity gap in otherwise identical ports | `PasswordImport.swift:232`; `PasswordImport.kt:254`; `docs/SPEC.md:2342` |
| 5 | Stale doc: import is said to put the OTPAuth URI into Notes; both apps turn it into the login's code and keep only unreadable or extra ones in Notes | `docs/APP-UI.md:1616-1617`; `PasswordImport.swift` `plan` |
| 6 | File sizes are formatted differently (system `ByteCountFormatter`, localised, vs a fixed `%.1f MB` in `Locale.US`) | `EntryList.swift` `fileSize`; `ListModel.kt:386-390` |

Documented gaps, not bugs (`docs/APP-UI.md:18-32`): no SSH ask answering on Android/desktop, no agent access on phones, credential exchange Apple only.
