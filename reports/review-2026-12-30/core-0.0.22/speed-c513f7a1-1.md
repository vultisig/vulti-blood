| Call | Rust µs | Blood µs | Blood / Rust |
|---|--:|--:|--:|
| totpCode | 0.46 | 0.33 | 0.73 |
| parseOtpauth | 0.57 | 0.46 | 0.80 |
| generatePassword | 1.26 | 0.43 | 0.34 |
| passwordHealth, 1,000 logins | 36338.45 | 16760.03 | 0.46 |
| loginsCsv, 1,000 logins | 1683.65 | 1594.50 | 0.95 |
| newLogin | 1.59 | 1.23 | 0.77 |
| totpFromSecret | 0.15 | 0.15 | 0.94 |
| normalizeVaultName | 0.07 | 0.05 | 0.70 |
| siteLabels | 0.20 | 0.20 | 0.98 |
| sealFile, 1 MB | 1460.39 | 945.51 | 0.65 |
| openFile, 1 MB | 1373.68 | 941.52 | 0.69 |
| planPasswordImport, 1,000 rows | 2375.44 | 2124.80 | 0.89 |
| a device's part of a setup: new, dealing, 3 shares | 1416.98 | 283.41 | 0.20 |
| SetupSession.finalize | 14581.55 | 1453.88 | 0.10 |
| createVaultUnlocked | 1042.62 | 578.26 | 0.55 |
| KeyShare.fromBytes | 170.37 | 138.00 | 0.81 |
| Vault.fromBytes | 2.41 | 1.35 | 0.56 |
| KeyShare.partialUnlock | 1575.85 | 621.32 | 0.39 |
| Vault.unlock | 6176.83 | 2706.93 | 0.44 |
| Vault.sealEntry | 722.51 | 382.74 | 0.53 |
| Vault.unlock and the first reconcile, 1000 logins | 746494.07 | 100465.35 | 0.13 |
| reconcile again, nothing new, 1000 logins | 22900.75 | 7052.98 | 0.31 |
| lock: the end of a session that has read 1000 logins | 1024.40 | 308.28 | 0.30 |
| VaultLog.fromBytes, 1000 logins | 1403.52 | 1039.01 | 0.74 |
| VaultLog.toBytes, 1000 logins | 1467.77 | 569.75 | 0.39 |
| VaultLog.summary, 1000 logins | 212.71 | 77.95 | 0.37 |
| VaultLog.sketch, 1000 logins | 438.01 | 380.38 | 0.87 |
| VaultLog.fingerprint, 1000 logins | 105.99 | 93.09 | 0.88 |
| VaultLog.deltaPartsFor a new device, 1000 logins | 2658.34 | 1010.10 | 0.38 |
| VaultLog.apply to an empty log, 1000 logins | 24047.58 | 4750.80 | 0.20 |
<!-- 1000 logins: the log is 3025956 bytes, the slot's JSON 4038704 -->
| one save: UnlockedVault.sealEntry, 1000 logins | 740.72 | 394.56 | 0.53 |
| one save: reconcile with one login changed, 1000 logins | 24776.17 | 9016.46 | 0.36 |
| one save: VaultSlot.open, 1000 logins | 4063.83 | 2198.92 | 0.54 |
| one save: VaultSlot.seal, 1000 logins | 4312.08 | 2124.94 | 0.49 |
| one save: entryIndex of the new list, 1000 logins | 1557.26 | 983.53 | 0.63 |
| one save, all of it, 1000 logins | 44870.53 | 19264.22 | 0.43 |
| EntryIndex.init, 1000 logins | 2669.40 | 1581.12 | 0.59 |
| EntryIndex.view, by name, 1000 logins | 23.73 | 14.09 | 0.59 |
| EntryIndex.view, by date, 1000 logins | 21.36 | 18.22 | 0.85 |
| EntryIndex.view, a search, 1000 logins | 8.19 | 5.06 | 0.62 |
| EntryIndex.view, "a" typed, 1000 logins | 49.77 | 18.37 | 0.37 |
| EntryIndex.view, "mail" typed, 1000 logins | 35.70 | 14.03 | 0.39 |
| EntryIndex.view, "amber" typed, 1000 logins | 17.84 | 7.06 | 0.40 |
| lock: the end of an EntryIndex, 1000 logins | 175.81 | 15.43 | 0.09 |
| open one letter: a view and siteLabels of its 51 rows, 1000 logins | 31.89 | 21.44 | 0.67 |
| QuickStore.rebuildWith, no memo yet, 1000 logins | 45100.54 | 41067.94 | 0.91 |
| QuickStore.rebuildWith, a memo of all, 1000 logins | 45369.87 | 9963.92 | 0.22 |
| QuickStore.get, 1000 logins | 447.81 | 30.07 | 0.07 |
| QuickStore.find, 1000 logins | 436.80 | 28.28 | 0.06 |
| QuickStore.toBytes, 1000 logins | 634.21 | 300.64 | 0.47 |
| lock: QuickKeyMemo.clear, 1000 logins | 64.97 | 5.38 | 0.08 |
| Vault.unlock and the first reconcile, 10000 logins | 7370375.83 | 938004.76 | 0.13 |
| reconcile again, nothing new, 10000 logins | 285351.40 | 121552.04 | 0.43 |
| lock: the end of a session that has read 10000 logins | 14088.73 | 6226.68 | 0.44 |
| VaultLog.fromBytes, 10000 logins | 21859.03 | 14419.79 | 0.66 |
| VaultLog.toBytes, 10000 logins | 24521.30 | 15440.68 | 0.63 |
| VaultLog.summary, 10000 logins | 4014.82 | 1488.18 | 0.37 |
| VaultLog.sketch, 10000 logins | 5307.34 | 3917.54 | 0.74 |
| VaultLog.fingerprint, 10000 logins | 1907.40 | 956.21 | 0.50 |
| VaultLog.deltaPartsFor a new device, 10000 logins | 46402.44 | 33293.15 | 0.72 |
| VaultLog.apply to an empty log, 10000 logins | 266670.28 | 72594.83 | 0.27 |
<!-- 10000 logins: the log is 30323448 bytes, the slot's JSON 40435360 -->
| one save: UnlockedVault.sealEntry, 10000 logins | 1076.56 | 617.69 | 0.57 |
| one save: reconcile with one login changed, 10000 logins | 302352.68 | 181176.81 | 0.60 |
| one save: VaultSlot.open, 10000 logins | 82418.70 | 44259.21 | 0.54 |
| one save: VaultSlot.seal, 10000 logins | 79335.46 | 36604.57 | 0.46 |
| one save: entryIndex of the new list, 10000 logins | 43447.50 | 17875.48 | 0.41 |
| one save, all of it, 10000 logins | 482892.05 | 229188.26 | 0.47 |
| EntryIndex.init, 10000 logins | 39025.67 | 23799.33 | 0.61 |
| EntryIndex.view, by name, 10000 logins | 631.41 | 242.07 | 0.38 |
| EntryIndex.view, by date, 10000 logins | 480.59 | 226.70 | 0.47 |
| EntryIndex.view, a search, 10000 logins | 217.70 | 53.72 | 0.25 |
| EntryIndex.view, "a" typed, 10000 logins | 1055.18 | 323.45 | 0.31 |
| EntryIndex.view, "mail" typed, 10000 logins | 746.21 | 270.23 | 0.36 |
| EntryIndex.view, "amber" typed, 10000 logins | 489.51 | 89.54 | 0.18 |
| lock: the end of an EntryIndex, 10000 logins | 3459.50 | 190.98 | 0.06 |
| open one letter: a view and siteLabels of its 634 rows, 10000 logins | 1098.93 | 609.22 | 0.55 |
| QuickStore.rebuildWith, no memo yet, 10000 logins | 500766.42 | 490059.69 | 0.98 |
| QuickStore.rebuildWith, a memo of all, 10000 logins | 495971.07 | 139392.15 | 0.28 |
| QuickStore.get, 10000 logins | 7395.26 | 68.01 | 0.01 |
| QuickStore.find, 10000 logins | 7139.49 | 54.72 | 0.01 |
| QuickStore.toBytes, 10000 logins | 9927.09 | 5723.10 | 0.58 |
| lock: QuickKeyMemo.clear, 10000 logins | 1107.21 | 72.61 | 0.07 |
| a session of two devices, both sides | 3644.37 | 2243.47 | 0.62 |
| SecureSession.seal and open, 900 KB | 1707.20 | 1121.67 | 0.66 |
| an SSH signature by two devices: sign, cosign, finish | 2310.77 | 1159.01 | 0.50 |
| sealEmergencyKey | 132308.95 | 130837.61 | 0.99 |
| emergencyGalleryPicture, 1024 x 1024 | 441066.92 | 378972.14 | 0.86 |
| HiddenPicture.hide, 1024 x 1024 | 12203949.48 | 13852479.89 | 1.14 |
| EmergencyKey.fromPicture | 684879.92 | 763613.91 | 1.11 |
