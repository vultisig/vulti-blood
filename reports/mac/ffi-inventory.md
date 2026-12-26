# What the Mac app calls in the Rust core

`vulti-ffi` at vultisig/vulti `3f6bfc16` (`align-core`), 2026-12-26. Read, not run: there is no Swift compiler here. An
experiment; nothing ships.

**How it was made.** `mac/tools/inventory.py` takes the surface from the generated `vulti_ffi.swift` and finds the calls in the
Swift by name and argument labels, with `#if` evaluated for macOS and comments and texts left out. The callable counts equal
those of the generated C header. Where two types have a method alike, the receivers were read and written down in
`mac/tools/receivers.json`. Features, secrets and state were read from the Rust, by hand (`mac/tools/coverage.tsv`).

**"The Mac app"** is the `Vulti` target and its AutoFill extension (`VultiMacAutoFill`). The AutoFill extension compiles the same `Shared/Core`
and calls nothing the app does not. The Safari extension, the native host and the MCP helper do not link the core at all.

**Reading the tables.** Secrets: whether secret bytes go in, come out, or both; an object that holds one counts as in. State: the
call makes, reads or changes an object that lives between calls. † is reached only with `VULTI_RUST` on. Paths are under
`apple/`, `Shared/` left out. Every call site, with signatures: `ffi-inventory.tsv`.

**All the calls are synchronous.** None is `async`: the app runs the slow ones in its own `Task.detached`.

## Totals

| Item | In vulti-ffi | The Mac app uses | It does not |
|---|---|---|---|
| free functions | 190 | 167 | 23 |
| constructors | 28 | 27 | 1 |
| methods | 115 | 100 | 15 |
| **callables** | 333 | 294 | 39 |
| callback methods (Swift gives them) | 4 | 4 | 0 |
| objects | 20 | 20 | 0 |
| records | 73 | 73 | 0 |
| enums | 12 | 12 | 0 |
| errors | 2 | 2 | 0 |

Of the callables the Mac app uses:

- **carry secrets:** 176 (in 102, out 18, both 56)
- **call back into Swift:** 20; **async:** 0
- **state:** 49 make an object, 80 read one, 16 change one, 149 hold nothing
- **can throw:** 131
- **reached only with `VULTI_RUST` on:** 33 (a Release build has it off and uses the Swift that was there)

## By feature

| Feature | Callables | Call sites | With secrets | Call back | Touch an object |
|---|---|---|---|---|---|
| [Unlock](#unlock) | 10 | 127 | 9 | 0 | 10 |
| [Vault session, decoy, activity](#vault-session-decoy-activity) | 23 | 89 | 13 | 0 | 18 |
| [List model](#list-model) | 8 | 8 | 6 | 0 | 7 |
| [Items and edits](#items-and-edits) | 28 | 50 | 14 | 0 | 0 |
| [Import, export, backup](#import-export-backup) | 16 | 21 | 13 | 0 | 8 |
| [Password generator](#password-generator) | 3 | 6 | 1 | 0 | 0 |
| [Password health](#password-health) | 3 | 5 | 2 | 0 | 0 |
| [One-time codes](#one-time-codes) | 6 | 29 | 6 | 0 | 1 |
| [Passkeys](#passkeys) | 6 | 8 | 6 | 1 | 1 |
| [Pairing and sync](#pairing-and-sync) | 40 | 221 | 18 | 6 | 23 |
| [Sharing](#sharing) | 18 | 26 | 10 | 1 | 2 |
| [Co-signers](#co-signers) | 13 | 24 | 11 | 1 | 8 |
| [Emergency key](#emergency-key) | 23 | 57 | 15 | 0 | 15 |
| [SSH](#ssh) | 23 | 46 | 9 | 1 | 9 |
| [Quick access (locked)](#quick-access-locked) | 18 | 32 | 13 | 8 | 16 |
| [Sites](#sites) | 7 | 18 | 0 | 0 | 0 |
| [Pictures](#pictures) | 5 | 7 | 2 | 0 | 2 |
| [Files](#files) | 18 | 45 | 7 | 0 | 5 |
| [Agent tools: ask-first grants](#agent-tools-ask-first-grants) | 4 | 5 | 4 | 0 | 0 |
| [Setup, reshare, add device](#setup-reshare-add-device) | 15 | 65 | 13 | 0 | 15 |
| [Vault names and slots](#vault-names-and-slots) | 7 | 35 | 4 | 2 | 5 |

### Unlock

| Call | Secrets | State | Calls back | Call sites |
|---|---|---|---|---|
| `KeyShare.fromBytes` | inout | makes |  | Core/AddDevice.swift:556, Core/Cosigner.swift:137, Core/Setup.swift:481, Core/Storage.swift:135 and 2 more |
| `KeyShare.deviceId` | in | reads |  | Core/AddDevice.swift:557, Core/CosignOwner.swift:328, Core/CosignOwner.swift:329, Core/Cosigner.swift:113 and 4 more |
| `KeyShare.epoch` | in | reads |  | Core/AddDevice.swift:222, Core/AddDevice.swift:481, Core/AddDevice.swift:541, Core/AddDevice.swift:558 and 34 more |
| `KeyShare.members` | in | reads |  | Core/Storage.swift:201 |
| `KeyShare.partialUnlock` | inout | reads |  | Core/CosignOwner.swift:211, Core/EmergencyKey.swift:147, Core/EmergencyKey.swift:148, Core/Setup.swift:258 and 9 more |
| `KeyShare.publicShares` | in | reads |  | Core/AddDevice.swift:128, Core/AddDevice.swift:304, Core/CosignOwner.swift:224, Core/CosignOwner.swift:412 and 10 more |
| `KeyShare.toBytes` | inout | reads |  | Core/Cosigner.swift:126, Core/EmergencyKey.swift:1081, Core/Setup.swift:254, Core/Storage.swift:142 and 1 more |
| `KeyShare.vaultPublicKey` | in | reads |  | Core/AddDevice.swift:164, Core/AddDevice.swift:308, Core/AddDevice.swift:481, Core/AddDevice.swift:484 and 16 more |
| `Vault.unlock` | inout | makes |  | Core/CosignOwner.swift:224, Core/EmergencyKey.swift:146, Core/Unlock.swift:406, Core/Unlock.swift:511 and 2 more |
| `Vault.unlockChallenge` | none | reads |  | Core/AddDevice.swift:100, Core/AddDevice.swift:507, Core/CosignOwner.swift:210, Core/CosignOwner.swift:272 and 12 more |

### Vault session, decoy, activity

| Call | Secrets | State | Calls back | Call sites |
|---|---|---|---|---|
| `ActivityBox.init` | none | makes |  | Core/SharedContainer.swift:89, Core/SharedContainer.swift:108, Core/VaultOps.swift:60 |
| `ActivityBox.fromBytes` | none | makes |  | Core/SharedContainer.swift:94, Core/VaultSession.swift:245 |
| `ActivityBox.record` | in | changes |  | Core/SharedContainer.swift:110 |
| `ActivityBox.toBytes` | none | reads |  | Core/SharedContainer.swift:99 |
| `UnlockedVault.addActivity` | in | changes |  | Core/VaultSession.swift:180 |
| `UnlockedVault.createDecoy` | in | makes |  | Core/EmergencyKey.swift:1178, Core/Setup.swift:85, Core/Setup.swift:234, Core/VaultOps.swift:34 |
| `UnlockedVault.keepDecoyActivity` | in | changes |  | Core/VaultOps.swift:53 |
| `UnlockedVault.mirror` | in | changes |  | Core/VaultOps.swift:43 |
| `UnlockedVault.openActivityBox` | in | reads |  | Core/VaultSession.swift:173, Core/VaultSession.swift:246 |
| `UnlockedVault.openDecoy` | inout | makes |  | Core/VaultOps.swift:31, Core/VaultOps.swift:42 |
| `UnlockedVault.reconcile` | inout | changes |  | Core/EmergencyKey.swift:1173, Core/VaultOps.swift:104, Core/VaultSession.swift:76 |
| `UnlockedVault.resolve` | in | changes |  | Core/VaultOps.swift:153 |
| `UnlockedVault.sealEntry` | in | reads |  | Core/EmergencyKey.swift:1180, Core/Setup.swift:89, Core/Setup.swift:238, Core/VaultOps.swift:115 and 1 more |
| `UnlockedVault.setActivityDecoy` | in | changes |  | Core/VaultOps.swift:61 |
| `Vault.fromBytes` | none | makes |  | Core/AddDevice.swift:499, Core/AddDevice.swift:500, Core/EmergencyKey.swift:1175, Core/Setup.swift:473 and 7 more |
| `Vault.sealEntry` | in | reads |  | Core/SharedContainer.swift:139, Core/VaultSession.swift:587 |
| `Vault.toBytes` | none | reads |  | Core/AddDevice.swift:181, Core/AutoSync.swift:1549, Core/AutoSync.swift:1742, Core/AutoSync.swift:1850 and 21 more |
| `activityBoxSize` | none | none |  | Core/AutoSync.swift:542, Core/AutoSync.swift:581, Core/AutoSync.swift:600, Core/AutoSync.swift:1246 |
| `activityEvent` | none | none |  | Core/UnlockedDevice.swift:137, Core/VaultSession.swift:146, Core/VaultSession.swift:348, Core/VaultSession.swift:370 and 3 more |
| `activityLine` | none | none |  | UI/AppModel.swift:3227 |
| `activityMaxShown` | none | none |  | UI/VaultViews.swift:2047 |
| `createVaultUnlocked` | inout | makes |  | Core/Setup.swift:83, Core/Setup.swift:231 |
| `decoyEntry` | none | none |  | Core/EmergencyKey.swift:1179, Core/Setup.swift:88, Core/Setup.swift:237, Core/VaultOps.swift:24 and 4 more |

### List model

| Call | Secrets | State | Calls back | Call sites |
|---|---|---|---|---|
| `EntryIndex.init` † | in | makes |  | Core/HeldList.swift:68 |
| `EntryIndex.factors` † | in | reads |  | Core/HeldList.swift:131 |
| `EntryIndex.passkeys` † | in | reads |  | Core/HeldList.swift:77 |
| `EntryIndex.pick` † | none | reads |  | Core/HeldList.swift:198 |
| `EntryIndex.site` † | in | reads |  | Core/HeldList.swift:146 |
| `EntryIndex.view` † | in | reads |  | Core/HeldList.swift:222 |
| `entryIndex` † | in | makes |  | Core/HeldList.swift:68 |
| `titleLetter` † | none | none |  | Core/EntryList.swift:240 |

### Items and edits

| Call | Secrets | State | Calls back | Call sites |
|---|---|---|---|---|
| `cleanAltHosts` | none | none |  | Core/EntryList.swift:202, Core/EntryList.swift:203, Core/EntryList.swift:223 |
| `cleanLabel` | none | none |  | Core/AgentMCP.swift:373, Core/AgentRotation.swift:453, UI/AppModel.swift:2391, UI/VaultViews.swift:1122 and 1 more |
| `entryUsage` | none | none |  | Core/UnlockedDevice.swift:663 |
| `idFromBarcode` | inout | none |  | Core/ItemScan.swift:76 |
| `idFromPrintedText` | inout | none |  | Core/ItemScan.swift:85 |
| `idFromText` | inout | none |  | Core/ItemScan.swift:79 |
| `itemKinds` | none | none |  | Core/Items.swift:8 |
| `itemPhotoLabel` | in | none |  | Core/ItemScan.swift:108 |
| `itemPhotos` | in | none |  | Core/ItemScan.swift:111, Core/ItemScan.swift:142 |
| `itemSearchText` | in | none |  | Core/ListBefore.swift:149 |
| `itemTitle` | in | none |  | Core/Items.swift:26, Core/QuickTier.swift:981, Core/SshAgent.swift:69 |
| `itemWithPhotos` | inout | none |  | Core/ItemScan.swift:123, Core/QuickTier.swift:654 |
| `labelMenu` | none | none |  | Core/EntryList.swift:140, Core/ListBefore.swift:191 |
| `loginLabelName` | none | none |  | Core/EntryList.swift:145 |
| `loginLabels` | none | none |  | Core/AgentRotation.swift:454, Core/EntryList.swift:135 |
| `normalizeLoginUrl` | none | none |  | Core/AgentRotation.swift:667, Core/EntryList.swift:321 |
| `openSiteUrl` | none | none |  | UI/HealthViews.swift:103, UI/HealthViews.swift:365, UI/VaultViews.swift:1067 |
| `pendingPassword` | in | none |  | UI/VaultViews.swift:1599 |
| `recentEntry` | none | none |  | Core/UnlockedDevice.swift:642 |
| `secondFactorLabel` | none | none |  | UI/VaultViews.swift:1019, UI/VaultViews.swift:1352, UI/VaultViews.swift:1604 |
| `secondFactorMethods` | none | none |  | Core/AgentMCP.swift:93, Core/AgentRotation.swift:436, Core/AgentRotation.swift:437, UI/VaultViews.swift:1352 |
| `usageLine` | none | none |  | Core/UnlockedDevice.swift:664 |
| `usesEntry` | none | none |  | Core/UnlockedDevice.swift:620 |
| `wifiFromQr` | inout | none |  | Core/WifiScan.swift:18 |
| `wifiQr` | inout | none |  | UI/ItemViews.swift:765, UI/ItemViews.swift:963, UI/RootView.swift:1509 |
| `withNoteLine` | in | none |  | Core/AgentRotation.swift:483 |
| `withPasswordHistory` | inout | none |  | Core/EntryList.swift:353 |
| `newLogin` † | inout | none |  | Core/EntryList.swift:311 |

### Import, export, backup

| Call | Secrets | State | Calls back | Call sites |
|---|---|---|---|---|
| `LoginImport.counts` † | none | reads |  | Core/PasswordImport.swift:53 |
| `LoginImport.listed` † | in | reads |  | Core/PasswordImport.swift:55 |
| `LoginImport.toSave` † | inout | reads |  | Core/PasswordImport.swift:77, Core/PasswordImport.swift:85 |
| `LoginImport.wipe` † | in | changes |  | Core/PasswordImport.swift:92 |
| `UnlockedVault.backupHeader` | in | reads |  | Core/Backup.swift:73 |
| `UnlockedVault.openBackup` | in | makes |  | Core/EmergencyKey.swift:1166, Core/VaultSession.swift:628 |
| `backupHeaderLength` | none | none |  | Core/Backup.swift:140, Core/Backup.swift:162 |
| `backupPreambleLength` | none | none |  | Core/Backup.swift:139, Core/Backup.swift:161 |
| `isCodeTransfer` | in | none |  | UI/AppModel.swift:2728 |
| `loginsCsv` | inout | none |  | Core/Backup.swift:80 |
| `parseCodeExport` | inout | none |  | UI/AppModel.swift:2752 |
| `parseCodeTransfer` | inout | none |  | UI/AppModel.swift:2729 |
| `planCodeImport` | in | none |  | UI/AppModel.swift:2766, UI/AppModel.swift:2775 |
| `importNotIn` † | in | none |  | Core/PasswordImport.swift:140 |
| `planImportRows` † | in | makes |  | Core/PasswordImport.swift:135 |
| `planPasswordImport` † | in | makes |  | Core/PasswordImport.swift:120 |

### Password generator

| Call | Secrets | State | Calls back | Call sites |
|---|---|---|---|---|
| `defaultPasswordStyle` | none | none |  | Core/AgentRotation.swift:111 |
| `generatePassword` | out | none |  | Core/AgentRotation.swift:114, Core/AgentRotation.swift:129, Core/AgentRotation.swift:132, UI/VaultViews.swift:1280 |
| `passwordStrength` | none | none |  | UI/VaultViews.swift:1333 |

### Password health

| Call | Secrets | State | Calls back | Call sites |
|---|---|---|---|---|
| `breachPrefixes` | in | none |  | Core/HealthModel.swift:113 |
| `changePasswordUrl` | none | none |  | Core/AgentRotation.swift:1036, Core/EntryList.swift:335 |
| `passwordHealth` | in | none |  | Core/AgentRotation.swift:413, Core/HealthModel.swift:87 |

### One-time codes

| Call | Secrets | State | Calls back | Call sites |
|---|---|---|---|---|
| `UnlockedVault.codePieces` | inout | reads |  | Core/AutoSync.swift:1743, Core/CosignPhone.swift:162, Core/UnlockedDevice.swift:162 |
| `parseOtpauth` | inout | none |  | Core/AgentRotation.swift:617, Core/BrowserBridge.swift:427, Core/BrowserBridge.swift:434, Core/PasswordImport.swift:335 and 3 more |
| `totpCode` | inout | none |  | Core/AgentRotation.swift:914, Core/AutoSync.swift:3009, Core/BrowserBridge.swift:230, Core/BrowserBridge.swift:249 and 6 more |
| `totpFixedValue` | inout | none |  | UI/AppModel.swift:741 |
| `totpFromSecret` | inout | none |  | Core/AgentRotation.swift:620, Core/BrowserBridge.swift:437, Core/PasswordImport.swift:324, Core/PasswordImport.swift:336 and 1 more |
| `totpJoin` | inout | none |  | Core/CosignOwner.swift:250, Core/QuickTier.swift:286, Core/QuickTier.swift:310 |

### Passkeys

| Call | Secrets | State | Calls back | Call sites |
|---|---|---|---|---|
| `QuickStore.passkeys` | out | reads | yes | Core/QuickTier.swift:710, Core/QuickTier.swift:727, Core/QuickTier.swift:764 |
| `passkeyAssert` | in | none |  | Core/PasskeyList.swift:152 |
| `passkeyCreate` | out | none |  | Core/QuickTier.swift:756 |
| `passkeyFolds` | in | none |  | Core/ListBefore.swift:9 |
| `passkeyIdentities` | in | none |  | Core/PasskeyList.swift:24 |
| `passkeyRegister` | in | none |  | Core/PasskeyList.swift:146 |

### Pairing and sync

| Call | Secrets | State | Calls back | Call sites |
|---|---|---|---|---|
| `SecureSession.open` | inout | changes |  | Core/Connection.swift:248, Core/Setup.swift:564 |
| `SecureSession.peerIdentity` | none | reads |  | Core/AddDevice.swift:94, Core/AddDevice.swift:117, Core/AddDevice.swift:394, Core/AddDevice.swift:416 and 35 more |
| `SecureSession.seal` | in | changes |  | Core/Connection.swift:302, Core/Connection.swift:306, Core/Connection.swift:372, Core/Setup.swift:558 |
| `SessionInitiator.init` | in | makes | yes | Core/AutoSync.swift:52, Core/HostServer.swift:25, Core/Setup.swift:528 |
| `SessionInitiator.finish` | in | makes | yes | Core/AutoSync.swift:66, Core/HostServer.swift:226, Core/Setup.swift:531 |
| `SessionInitiator.qr` | out | reads |  | Core/AutoSync.swift:53, Core/HostServer.swift:26, Core/Setup.swift:529 |
| `SessionResponder.init` | in | makes | yes | Core/AddDevice.swift:388, Core/AutoSync.swift:2168, Core/AutoSync.swift:2723, Core/CosignWatch.swift:85 and 5 more |
| `SessionResponder.complete` | in | makes |  | Core/AddDevice.swift:391, Core/AutoSync.swift:2178, Core/AutoSync.swift:2728, Core/CosignWatch.swift:88 and 5 more |
| `SessionResponder.response` | none | reads |  | Core/AddDevice.swift:390, Core/AutoSync.swift:2169, Core/AutoSync.swift:2724, Core/CosignWatch.swift:87 and 5 more |
| `VaultLog.init` | none | makes |  | Core/AddDevice.swift:531, Core/AutoSync.swift:400, Core/AutoSync.swift:408, Core/AutoSync.swift:445 and 7 more |
| `VaultLog.fromBytes` | none | makes |  | Core/AutoSync.swift:408, Core/AutoSync.swift:409, Core/AutoSync.swift:448, Core/AutoSync.swift:476 and 4 more |
| `VaultLog.add` | none | changes |  | Core/EmergencyKey.swift:1180, Core/Setup.swift:89, Core/Setup.swift:238, Core/SharedContainer.swift:183 and 5 more |
| `VaultLog.apply` | none | changes |  | Core/AddDevice.swift:534, Core/AutoSync.swift:411, Core/AutoSync.swift:446, Core/AutoSync.swift:450 and 4 more |
| `VaultLog.count` | none | reads |  | Core/AutoSync.swift:527 |
| `VaultLog.deltaFor` | none | reads |  | Core/AutoSync.swift:410, Core/AutoSync.swift:447, Core/AutoSync.swift:483, Core/AutoSync.swift:517 and 3 more |
| `VaultLog.deltaPartsFor` | none | reads |  | Core/AutoSync.swift:434, Core/Unlock.swift:527, Core/VaultSession.swift:726 |
| `VaultLog.deltaPartsForSketch` | none | reads |  | Core/VaultSession.swift:664 |
| `VaultLog.fingerprint` | none | reads |  | Core/VaultSession.swift:659 |
| `VaultLog.sketch` | none | reads |  | Core/VaultSession.swift:656 |
| `VaultLog.summary` | none | reads |  | Core/AutoSync.swift:410, Core/AutoSync.swift:423, Core/AutoSync.swift:447, Core/AutoSync.swift:483 and 17 more |
| `VaultLog.toBytes` | none | reads |  | Core/AutoSync.swift:400, Core/AutoSync.swift:451, Core/Storage.swift:455, Core/Storage.swift:547 and 1 more |
| `VaultLog.version` | none | reads |  | Core/AutoSync.swift:449, Core/AutoSync.swift:450, Core/VaultSession.swift:435 |
| `deltaChanges` | none | none |  | Core/Link.swift:160, Core/Link.swift:333 |
| `deviceEntry` | none | none |  | Core/UnlockedDevice.swift:520, Core/VaultOps.swift:45 |
| `newPqIdentitySeed` | out | none |  | Core/Identity.swift:197, Core/Identity.swift:361 |
| `openDevicePackage` | inout | none | yes | Core/AutoSync.swift:835 |
| `openUnsyncedNote` | inout | none | yes | Core/QuickTier.swift:469, Core/QuickTier.swift:475, Core/QuickTier.swift:486, Core/QuickTier.swift:844 and 1 more |
| `ownIdentity` | in | reads | yes | Core/AddDevice.swift:81, Core/AddDevice.swift:393, Core/EmergencyKey.swift:1023, Core/EmergencyKey.swift:1183 and 7 more |
| `packDelta` | none | none |  | Core/Wire.swift:69 |
| `packSummary` | none | none |  | Core/Wire.swift:68 |
| `qrLink` | inout | none |  | UI/Common.swift:127 |
| `qrWithTailcat` | inout | none |  | Core/HostServer.swift:173, Core/HostServer.swift:182 |
| `qrWithVault` | inout | none |  | Core/HostServer.swift:175 |
| `readOffer` | in | none |  | Core/AddDevice.swift:380, Core/AutoSync.swift:54, Core/AutoSync.swift:2149, Core/AutoSync.swift:2718 and 11 more |
| `sealDevicePackage` | in | none |  | Core/AutoSync.swift:1741 |
| `sealUnsyncedNote` | in | none |  | Core/AutoSync.swift:1376, Core/AutoSync.swift:1386, Core/LockedInbox.swift:514, Core/LockedInbox.swift:626 and 3 more |
| `sketchFingerprint` | none | none |  | Core/Link.swift:107, Core/Link.swift:330 |
| `splitQr` | inout | none |  | Core/CosignWatch.swift:55, Core/Cosigner.swift:265, UI/AppModel.swift:1507, UI/AppModel.swift:1512 and 1 more |
| `unpackSync` | none | none |  | Core/Wire.swift:79 |
| `unseenDevices` | none | none |  | UI/LostDeviceViews.swift:54 |

### Sharing

| Call | Secrets | State | Calls back | Call sites |
|---|---|---|---|---|
| `UnlockedVault.acceptedIdOf` | in | reads |  | Core/VaultSession.swift:392 |
| `UnlockedVault.memberSaveAllowed` | in | reads |  | Core/VaultSession.swift:389 |
| `acceptedEntryId` | none | none |  | Core/LockedInbox.swift:617, Core/SharedContainer.swift:146 |
| `acceptedSaveId` | in | none |  | Core/SharedContainer.swift:145 |
| `memberShare` | none | none |  | Core/Sharing.swift:40 |
| `openSharePackage` | inout | none | yes | Core/AutoSync.swift:861, Core/ShareSession.swift:226, Core/ShareSession.swift:230, Core/SharedFolder.swift:415 and 2 more |
| `sealSharePackage` | in | none |  | Core/Sharing.swift:217 |
| `setMemberShare` | none | none |  | Core/VaultSession.swift:277 |
| `shareKinds` | none | none |  | Core/Sharing.swift:151 |
| `shareMemberSaves` | none | none |  | Core/VaultSession.swift:392 |
| `shareOwnChoice` | none | none |  | Core/VaultSession.swift:301, Core/VaultSession.swift:303 |
| `shareStatusEntry` | none | none |  | Core/VaultSession.swift:469 |
| `shareableKinds` | in | none |  | Core/Sharing.swift:147, UI/AppModel.swift:175 |
| `sharedBlobs` | in | none |  | Core/Sharing.swift:92 |
| `sharedDigest` | in | none |  | Core/Sharing.swift:86 |
| `sharedEntry` | none | none |  | Core/Sharing.swift:34 |
| `sharedLogins` | inout | none |  | Core/Sharing.swift:45 |
| `sharedIds` | in | none |  | Core/Sharing.swift:52 |

### Co-signers

| Call | Secrets | State | Calls back | Call sites |
|---|---|---|---|---|
| `UnlockedVault.cosignProof` | in | reads |  | Core/CosignOwner.swift:350, Core/CosignOwner.swift:516 |
| `UnlockedVault.cosignProofOk` | in | reads |  | Core/CosignOwner.swift:482, Core/CosignOwner.swift:522 |
| `UnlockedVault.cosignerPieces` | inout | reads |  | Core/CosignOwner.swift:262, Core/CosignOwner.swift:411 |
| `cosignUnlock` | inout | reads |  | Core/Cosigner.swift:67 |
| `cosignerFirstId` | none | none |  | Core/Cosigner.swift:33 |
| `cosignerLastId` | none | none |  | Core/Cosigner.swift:33 |
| `enrollCosigner` | inout | makes |  | Core/Cosigner.swift:241 |
| `enrollPart` | inout | reads |  | Core/CosignOwner.swift:330, Core/CosignOwner.swift:409, Core/CosignOwner.swift:484, Core/CosignOwner.swift:546 and 1 more |
| `newEnrollSeed` | out | none |  | Core/CosignOwner.swift:309 |
| `nextCosignerId` | in | reads |  | Core/CosignOwner.swift:305 |
| `openEnrollPart` | out | none | yes | Core/Cosigner.swift:240 |
| `sealEnrollPart` | in | none |  | Core/CosignOwner.swift:330, Core/CosignOwner.swift:409, Core/CosignOwner.swift:484, Core/CosignOwner.swift:546 and 1 more |
| `shareWithCosigner` | inout | makes |  | Core/CosignOwner.swift:223 |

### Emergency key

| Call | Secrets | State | Calls back | Call sites |
|---|---|---|---|---|
| `EmergencyKey.open` | in | makes |  | Core/EmergencyKey.swift:132 |
| `EmergencyKey.epoch` | none | reads |  | Core/EmergencyKey.swift:172 |
| `EmergencyKey.isHidden` | none | reads |  | Core/EmergencyKey.swift:170 |
| `EmergencyKey.isKeyOf` | in | reads |  | Core/EmergencyKey.swift:171, Core/EmergencyKey.swift:611 |
| `EmergencyKey.shareFor` | inout | makes |  | Core/EmergencyKey.swift:142, Core/EmergencyKey.swift:169 |
| `HiddenPicture.init` | out | makes |  | Core/EmergencyKey.swift:782, Core/EmergencyKey.swift:1131, Core/Setup.swift:80, Core/Setup.swift:223 |
| `HiddenPicture.decoy` | out | makes |  | Core/EmergencyKey.swift:782, UI/EmergencyModel.swift:695 |
| `HiddenPicture.fromBytes` | in | makes |  | Core/EmergencyKey.swift:960, Core/Setup.swift:489 |
| `HiddenPicture.bytes` | out | reads |  | Core/EmergencyKey.swift:847, Core/Setup.swift:255 |
| `HiddenPicture.seal` | in | reads |  | Core/EmergencyKey.swift:783, Core/EmergencyKey.swift:1132, Core/Setup.swift:81, Core/Setup.swift:224 and 1 more |
| `KeyShare.hasEmergencyKey` | in | reads |  | UI/AppModel.swift:1619 |
| `KeyShare.withSealedKey` | inout | makes |  | Core/EmergencyKey.swift:785, Core/EmergencyKey.swift:940, Core/EmergencyKey.swift:1133, Core/Setup.swift:82 and 2 more |
| `decoyEmergencyCode` | in | none |  | Core/EmergencyKey.swift:112 |
| `decoyEmergencyKey` | in | none |  | Core/EmergencyKey.swift:100 |
| `emergencyDecoySealed` | none | none |  | Core/EmergencyKey.swift:118 |
| `emergencyDeviceId` | none | none |  | Core/AddDevice.swift:424, Core/AddDevice.swift:425, Core/AddDevice.swift:557, Core/EmergencyKey.swift:766 and 9 more |
| `emergencyMembers` | none | none |  | Core/EmergencyKey.swift:695, Core/EmergencyKey.swift:917 |
| `isEmergencyKey` | none | none |  | Core/EmergencyKey.swift:70, UI/AppModel.swift:1502, UI/EmergencyModel.swift:572 |
| `minPassphraseLength` | none | none |  | Core/EmergencyKey.swift:81 |
| `restoreUnlock` | in | makes |  | Core/EmergencyKey.swift:1165 |
| `sealEmergencyCode` | in | reads |  | Core/EmergencyKey.swift:110 |
| `sealEmergencyKey` | in | reads |  | Core/EmergencyKey.swift:99 |
| `spareKeyId` | none | none |  | Core/AddDevice.swift:425, Core/EmergencyKey.swift:1127, Core/Setup.swift:59 |

### SSH

| Call | Secrets | State | Calls back | Call sites |
|---|---|---|---|---|
| `KeyShare.hasSigningRoot` | in | reads |  | Core/AddDevice.swift:44, Core/QuickTier.swift:189, UI/AppModel.swift:2955, UI/AppModel.swift:2958 |
| `KeyShare.sshNewKey` | in | reads |  | UI/AppModel.swift:2964 |
| `KeyShare.sshSealedShare` | in | reads |  | Core/QuickTier.swift:190 |
| `SshShare.cosign` | in | reads |  | Core/SshAsks.swift:250 |
| `SshShare.deviceId` | in | reads |  | Core/SshAsks.swift:119, Core/SshAsks.swift:252, Core/SshAsks.swift:255 |
| `SshShare.sign` | inout | makes |  | Core/SshAsks.swift:120 |
| `SshSignSession.commitment` | in | reads |  | Core/SshAsks.swift:127 |
| `SshSignSession.finish` | in | changes |  | Core/SshAsks.swift:141 |
| `sshAgentBodyLength` | none | none |  | Core/SshAgent.swift:314 |
| `sshAgentFailure` | none | none |  | Core/SshAgent.swift:252, Core/SshAgent.swift:255, Core/SshAgent.swift:259 |
| `sshAgentIdentities` | none | none |  | Core/SshAgent.swift:247 |
| `sshAgentRequest` | none | none |  | Core/SshAgent.swift:245 |
| `sshAgentSignature` | none | none |  | Core/SshAgent.swift:257 |
| `sshAuthorizedKey` | none | none |  | UI/AppModel.swift:2966, UI/AppModel.swift:2981 |
| `sshDescribe` | none | none |  | Core/SshAgent.swift:250, Core/SshAsks.swift:185 |
| `sshDeviceKey` | none | none |  | Core/SshAgent.swift:173 |
| `sshDeviceSignature` | none | none |  | Mac/SshAgentService.swift:82 |
| `sshFingerprint` | none | none |  | UI/RootView.swift:1758 |
| `sshKeyBlob` | none | none |  | Core/SshAgent.swift:66, UI/AppModel.swift:2997 |
| `sshKeyIdField` | none | none |  | Core/SshAgent.swift:67, UI/AppModel.swift:2967, UI/ItemViews.swift:710 |
| `sshOpenShare` | out | makes | yes | Core/QuickTier.swift:211 |
| `sshSignerField` | none | none |  | Core/SshAgent.swift:63, UI/AppModel.swift:2967, UI/AppModel.swift:2982, UI/AppModel.swift:2991 and 4 more |
| `sshSignerTwo` | none | none |  | Core/SshAgent.swift:30, Core/SshAgent.swift:64, Core/SshAgent.swift:68, UI/AppModel.swift:2967 and 1 more |

### Quick access (locked)

| Call | Secrets | State | Calls back | Call sites |
|---|---|---|---|---|
| `QuickKeyMemo.init` | none | makes |  | Core/QuickTier.swift:225, Core/QuickTier.swift:960, Core/UnlockedDevice.swift:63 |
| `QuickKeyMemo.open` | in | makes |  | Core/QuickTier.swift:226 |
| `QuickKeyMemo.clear` | in | changes |  | Core/UnlockedDevice.swift:342 |
| `QuickKeyMemo.count` | none | reads |  | Core/QuickTier.swift:232 |
| `QuickKeyMemo.seal` | in | reads |  | Core/QuickTier.swift:234 |
| `QuickStore.init` | none | makes |  | Core/QuickTier.swift:146 |
| `QuickStore.fromBytes` | none | makes |  | Core/QuickTier.swift:146 |
| `QuickStore.rebuild` | in | makes | yes | Core/QuickTier.swift:959 |
| `QuickStore.rebuildRanked` | in | makes | yes | Core/QuickTier.swift:960 |
| `QuickStore.rebuildWith` | in | makes | yes | Core/QuickTier.swift:958 |
| `QuickStore.find` | out | reads | yes | Core/QuickTier.swift:325, Core/QuickTier.swift:413, Core/QuickTier.swift:419, Core/QuickTier.swift:738 |
| `QuickStore.findWithFiles` | out | reads | yes | Core/QuickTier.swift:281, Core/QuickTier.swift:359, Core/QuickTier.swift:383 |
| `QuickStore.get` | out | reads | yes | Core/QuickTier.swift:257, Core/QuickTier.swift:279, Core/QuickTier.swift:303, Core/QuickTier.swift:532 and 1 more |
| `QuickStore.toBytes` | none | reads |  | Core/QuickTier.swift:167 |
| `QuickStore.upsert` | in | changes | yes | Core/QuickTier.swift:694, Core/QuickTier.swift:768 |
| `QuickStore.upsertEdit` | in | changes | yes | Core/QuickTier.swift:544, Core/QuickTier.swift:582, Core/QuickTier.swift:692 |
| `changedSince` | in | none |  | Core/AutoSync.swift:1276 |
| `quickFindInEntriesRanked` | inout | none |  | Core/QuickTier.swift:89 |

### Sites

| Call | Secrets | State | Calls back | Call sites |
|---|---|---|---|---|
| `normalizeHost` | none | none |  | Mac/BrowserService.swift:420, Core/AgentRotation.swift:886, Core/AgentRotation.swift:892, Core/BrowserBridge.swift:394 and 8 more |
| `siteClean` † | none | none |  | Core/QuickTier.swift:1164 |
| `siteLabels` † | none | none |  | Core/QuickTier.swift:1240 |
| `siteLookup` † | none | none |  | Core/QuickTier.swift:1282 |
| `siteOfLogin` † | none | none |  | Core/QuickTier.swift:1289 |
| `siteToStore` † | none | none |  | Core/QuickTier.swift:1225 |
| `siteWithoutWww` † | none | none |  | Core/QuickTier.swift:1232 |

### Pictures

| Call | Secrets | State | Calls back | Call sites |
|---|---|---|---|---|
| `EmergencyKey.fromPicture` | out | makes |  | Core/EmergencyKey.swift:125, Core/EmergencyKey.swift:610 |
| `HiddenPicture.hide` | in | reads |  | UI/EmergencyModel.swift:21 |
| `emergencyGalleryCount` | none | none |  | UI/EmergencyModel.swift:34 |
| `emergencyGalleryPicture` | none | none |  | UI/EmergencyModel.swift:39, UI/EmergencyModel.swift:250 |
| `emergencyGalleryStyle` | none | none |  | UI/EmergencyModel.swift:43 |

### Files

| Call | Secrets | State | Calls back | Call sites |
|---|---|---|---|---|
| `EntryIndex.countIn` † | in | reads |  | Core/HeldList.swift:160 |
| `EntryIndex.filesFound` † | in | reads |  | Core/HeldList.swift:163 |
| `EntryIndex.filesIn` † | in | reads |  | Core/HeldList.swift:156 |
| `EntryIndex.folders` † | in | reads |  | Core/HeldList.swift:152 |
| `EntryIndex.moved` † | in | reads |  | Core/HeldList.swift:167 |
| `fileBlobId` | none | none |  | Core/Backup.swift:145, Core/Link.swift:551, Core/LockedInbox.swift:845, Core/SharedFolder.swift:342 |
| `folderPath` | none | none |  | Core/BlobStore.swift:93, Core/EntryList.swift:453, Core/Items.swift:35, Core/ListBefore.swift:307 |
| `isFileBlobId` | none | none |  | Core/AutoSync.swift:2490, Core/BlobStore.swift:16, Core/BlobStore.swift:42, Core/Link.swift:492 and 10 more |
| `maxBlobSize` | none | none |  | Core/Link.swift:537, Core/LockedInbox.swift:832, Core/SharedFolder.swift:125 |
| `maxFileSize` | none | none |  | Core/BlobStore.swift:87, Core/Photos.swift:51, UI/AppModel.swift:2483, UI/AppModel.swift:2487 and 2 more |
| `openFile` | inout | none |  | Core/BlobStore.swift:113, Core/Sharing.swift:501 |
| `sealFile` | inout | none |  | Core/BlobStore.swift:88 |
| `fileSize` † | none | none |  | Core/HeldList.swift:262 |
| `fileType` † | none | none |  | Core/EntryList.swift:106 |
| `folderMoved` † | none | none |  | Core/EntryList.swift:493 |
| `folderNamed` † | none | none |  | Core/EntryList.swift:500 |
| `foldersInOrder` † | none | none |  | Core/EntryList.swift:448 |
| `foldersInside` † | none | none |  | Core/EntryList.swift:482 |

### Agent tools: ask-first grants

| Call | Secrets | State | Calls back | Call sites |
|---|---|---|---|---|
| `grantItem` | inout | none |  | Core/LoginAsks.swift:453 |
| `memberLogins` | inout | none |  | Core/Sharing.swift:63 |
| `runningGrants` | inout | none |  | Core/AutoSync.swift:1949 |
| `sealLoginGrant` | in | none |  | Core/AutoSync.swift:1952, Core/LoginAsks.swift:460 |

### Setup, reshare, add device

| Call | Secrets | State | Calls back | Call sites |
|---|---|---|---|---|
| `KeyShare.isOneDevice` | in | reads |  | Core/Storage.swift:197 |
| `ReshareSession.init` | in | makes |  | Core/AddDevice.swift:145, Core/AddDevice.swift:288, Core/EmergencyKey.swift:731, Core/EmergencyKey.swift:918 and 4 more |
| `ReshareSession.dealing` | none | reads |  | Core/AddDevice.swift:147, Core/AddDevice.swift:289, Core/EmergencyKey.swift:732, Core/EmergencyKey.swift:919 and 2 more |
| `ReshareSession.shareFor` | inout | reads |  | Core/AddDevice.swift:154, Core/AddDevice.swift:155, Core/AddDevice.swift:156, Core/AddDevice.swift:295 and 9 more |
| `SetupSession.init` | out | makes |  | Core/Setup.swift:116, Core/Setup.swift:430 |
| `SetupSession.oneDevice` | out | makes |  | Core/Setup.swift:61, Core/Setup.swift:62, Core/Setup.swift:63 |
| `SetupSession.twoDevices` | out | makes |  | Core/Setup.swift:115, Core/Setup.swift:118, Core/Setup.swift:429 |
| `SetupSession.dealing` | none | reads |  | Core/Setup.swift:66, Core/Setup.swift:174, Core/Setup.swift:175, Core/Setup.swift:431 |
| `SetupSession.finalize` | inout | makes |  | Core/Setup.swift:71, Core/Setup.swift:217, Core/Setup.swift:219, Core/Setup.swift:468 |
| `SetupSession.members` | in | reads |  | Core/Setup.swift:434 |
| `SetupSession.shareFor` | inout | reads |  | Core/Setup.swift:70, Core/Setup.swift:189, Core/Setup.swift:191, Core/Setup.swift:194 and 7 more |
| `addDeviceFinalize` | inout | makes |  | Core/AddDevice.swift:473, Core/EmergencyKey.swift:1056 |
| `emergencyFinalize` | inout | makes |  | Core/EmergencyKey.swift:756, Core/EmergencyKey.swift:931 |
| `newKeysFinalize` | inout | makes |  | Core/EmergencyKey.swift:1124 |
| `reshareFinalize` | inout | makes |  | Core/AddDevice.swift:162, Core/AddDevice.swift:304, Core/AddDevice.swift:475, Core/EmergencyKey.swift:1058 |

### Vault names and slots

| Call | Secrets | State | Calls back | Call sites |
|---|---|---|---|---|
| `VaultSlot.decoy` | in | makes | yes | Core/Storage.swift:390 |
| `VaultSlot.derive` | in | makes | yes | Core/Storage.swift:359 |
| `VaultSlot.open` | inout | reads |  | Core/Storage.swift:365, Core/Storage.swift:486, Core/Storage.swift:524 |
| `VaultSlot.seal` | in | reads |  | Core/Storage.swift:474, Core/Storage.swift:528 |
| `VaultSlot.tag` | none | reads |  | Core/Storage.swift:316, Core/Storage.swift:368, Core/Storage.swift:473, Core/Storage.swift:494 and 9 more |
| `decoyVaultSlot` | none | none |  | Core/Storage.swift:352 |
| `normalizeVaultName` | none | none |  | Core/AddDevice.swift:536, Core/EmergencyKey.swift:88, Core/EmergencyKey.swift:1182, Core/Setup.swift:57 and 10 more |

## Callbacks

| Swift gives | Secrets | Note |
|---|---|---|
| `DeviceKeyProvider.ecdh` | out | callback into the hardware key; vaults uses a vc_device_new handle instead |
| `IdentityKeyProvider.publicKey` | none | callback |
| `IdentityKeyProvider.sign` | in | callback; the P-256 key stays in hardware |
| `IdentityKeyProvider.pqSeed` | out | callback; hands over the ML-DSA seed |

## What the Mac app does not use

"Kotlin (by name)" means the name is called somewhere in `android/` or `desktop/`: a method there may be another type's.

| Item | Kind | Used by |
|---|---|---|
| `EntryIndex.count` | method | Kotlin (by name) |
| `KeyShare.sealedKey` | method | Kotlin (by name) |
| `KeyShare.signingEpoch` | method | nothing found |
| `KeyShare.sshCosign` | method | nothing found |
| `KeyShare.sshPublicKey` | method | Kotlin (by name), Mac harness |
| `KeyShare.sshSign` | method | nothing found |
| `QuickKeyMemo.copy` | method | Kotlin (by name) |
| `QuickStore.addDecoys` | method | nothing found |
| `QuickStore.count` | method | Kotlin (by name) |
| `QuickStore.put` | method | Kotlin (by name) |
| `SecureSession.confirmationCode` | method | Kotlin (by name) |
| `SecureSession.purpose` | method | nothing found |
| `SshShare.epoch` | method | Kotlin (by name) |
| `SshShare.publicKey` | method | Kotlin (by name) |
| `UnlockedVault.openEntry` | method | Kotlin (by name) |
| `Vault.create` | constructor | Kotlin (by name), Mac harness |
| `activityBoxCells` | function | Kotlin (by name), Mac harness |
| `base64url` | function | nothing found |
| `codeFromLink` | function | iPhone or watch, Kotlin (by name) |
| `defaultVaultName` | function | nothing found |
| `editFields` | function | nothing found |
| `passkeyAaguid` | function | nothing found |
| `passkeyClientDataJson` | function | Kotlin (by name) |
| `passwordBits` | function | Kotlin (by name) |
| `quickFindInEntries` | function | Kotlin (by name) |
| `quickKeyOperations` | function | Kotlin (by name) |
| `rosterFingerprint` | function | nothing found |
| `openLoginGrant` | function | Kotlin (by name), Mac harness |
| `unrecordedDevices` | function | nothing found |
| `isCosignerId` | function | nothing found |
| `proveHoldsShare` | function | nothing found |
| `shareCosigners` | function | nothing found |
| `shareWithoutCosigner` | function | nothing found |
| `verifyHoldsShare` | function | nothing found |
| `healthOldAfterDays` | function | Kotlin (by name), Mac harness |
| `maxPasswordImport` | function | Kotlin (by name), Mac harness |
| `siteFromText` | function | Kotlin (by name) |
| `siteQuery` | function | Kotlin (by name) |
| `siteTypedHost` | function | Kotlin (by name) |

Types it does not reach: none.

## Types it reaches

- **objects:** `ActivityBox`, `EmergencyKey`, `EntryIndex`, `HiddenPicture`, `IndexPick`, `KeyShare`, `LoginImport`, `QuickKeyMemo`, `QuickStore`, `ReshareSession`, `SecureSession`, `SessionInitiator`, `SessionResponder`, `SetupSession`, `SshShare`, `SshSignSession`, `UnlockedVault`, `Vault`, `VaultLog`, `VaultSlot`
- **records:** `ActivityEvent`, `AskFirstLogin`, `AskHealth`, `BackupBlob`, `CosignerPiece`, `Credential`, `DecoyActivity`, `DecoySlot`, `DecoyState`, `DeviceBehind`, `DevicePackage`, `DeviceSeen`, `DeviceUses`, `Entry`, `EntryUsage`, `FileRef`, `FoundCard`, `FoundItem`, `FoundLogin`, `GrantLogin`, `ImportedCodes`, `IndexAsk`, `IndexFactorChoice`, `IndexGroup`, `IndexMove`, `IndexPasskey`, `IndexSite`, `IndexView`, `InitiatorResult`, `Item`, `ItemField`, `ItemKind`, `ListedLogin`, `LoginGrant`, `LoginHealth`, `LoginImportCounts`, `LoginImportRow`, `MarkedPicture`, `MemberGrant`, `MemberLogins`, `MemberStatus`, `NewVault`, `OfferInfo`, `OpenedBackup`, `Passkey`, `PasskeyAssertion`, `PasskeyFold`, `PasskeyIdentity`, `PasskeyRegistration`, `PasswordHealth`, `PasswordStyle`, `PastPassword`, `PendingSave`, `RecentUse`, `RestoredPair`, `ScannedQr`, `SealedFile`, `SecondFactor`, `ShareKind`, `SharePackage`, `ShareStatus`, `SharedMember`, `SharedState`, `SiteLabels`, `SkippedCode`, `SshIdentity`, `SshKey`, `SyncResult`, `Totp`, `TotpCode`, `UnsyncedNote`, `UsageRecord`, `VaultContents`
- **enums:** `CodePlacement`, `CodeSkipReason`, `IndexFactor`, `IndexKind`, `IndexPill`, `IndexSort`, `PendingPassword`, `SaveResolution`, `SessionPurpose`, `SshAgentRequest`, `SshRequest`, `TotpAlgorithm`
- **errors:** `LoginImportError`, `VultiError`
