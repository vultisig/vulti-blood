| Call | Rust µs | Blood µs | Blood / Rust |
|---|--:|--:|--:|
| totpCode | 0.56 | 0.50 | 0.88 |
| parseOtpauth | 0.86 | 0.72 | 0.83 |
| generatePassword | 1.30 | 0.45 | 0.34 |
| passwordHealth, 1,000 logins | 36614.45 | 16750.06 | 0.46 |
| loginsCsv, 1,000 logins | 1686.02 | 1626.89 | 0.96 |
| newLogin | 1.58 | 1.22 | 0.77 |
| totpFromSecret | 0.15 | 0.14 | 0.94 |
| normalizeVaultName | 0.07 | 0.05 | 0.72 |
| siteLabels | 0.20 | 0.20 | 0.97 |
| sealFile, 1 MB | 1802.87 | 1180.68 | 0.65 |
| openFile, 1 MB | 1720.81 | 1195.90 | 0.69 |
| planPasswordImport, 1,000 rows | 3028.13 | 2650.94 | 0.88 |
| a device's part of a setup: new, dealing, 3 shares | 1782.47 | 356.21 | 0.20 |
| SetupSession.finalize | 18536.43 | 1823.85 | 0.10 |
| createVaultUnlocked | 1066.51 | 588.57 | 0.55 |
| KeyShare.fromBytes | 171.96 | 136.92 | 0.80 |
| Vault.fromBytes | 2.42 | 1.35 | 0.56 |
| KeyShare.partialUnlock | 1560.28 | 616.04 | 0.39 |
| Vault.unlock | 6137.81 | 2705.61 | 0.44 |
| Vault.sealEntry | 722.01 | 382.89 | 0.53 |
| Vault.unlock and the first reconcile, 1000 logins | 744574.49 | 94477.58 | 0.13 |
| reconcile again, nothing new, 1000 logins | 22787.55 | 7153.04 | 0.31 |
| lock: the end of a session that has read 1000 logins | 907.72 | 311.62 | 0.34 |
| VaultLog.fromBytes, 1000 logins | 1235.12 | 901.69 | 0.73 |
| VaultLog.toBytes, 1000 logins | 1202.74 | 486.26 | 0.40 |
| VaultLog.summary, 1000 logins | 167.47 | 60.07 | 0.36 |
| VaultLog.sketch, 1000 logins | 344.30 | 298.12 | 0.87 |
| VaultLog.fingerprint, 1000 logins | 82.95 | 72.83 | 0.88 |
| VaultLog.deltaPartsFor a new device, 1000 logins | 2138.55 | 873.43 | 0.41 |
| VaultLog.apply to an empty log, 1000 logins | 19365.62 | 3941.88 | 0.20 |
<!-- 1000 logins: the log is 3025956 bytes, the slot's JSON 4038704 -->
| one save: UnlockedVault.sealEntry, 1000 logins | 585.97 | 313.49 | 0.53 |
| one save: reconcile with one login changed, 1000 logins | 23888.64 | 8981.28 | 0.38 |
| one save: VaultSlot.open, 1000 logins | 4995.13 | 2749.22 | 0.55 |
| one save: VaultSlot.seal, 1000 logins | 5264.86 | 2709.45 | 0.51 |
| one save: entryIndex of the new list, 1000 logins | 1545.28 | 982.40 | 0.64 |
| one save, all of it, 1000 logins | 54434.14 | 23604.51 | 0.43 |
| EntryIndex.init, 1000 logins | 2717.33 | 1626.26 | 0.60 |
| EntryIndex.view, by name, 1000 logins | 31.08 | 18.31 | 0.59 |
| EntryIndex.view, by date, 1000 logins | 27.60 | 22.48 | 0.81 |
| EntryIndex.view, a search, 1000 logins | 10.45 | 6.61 | 0.63 |
| EntryIndex.view, "a" typed, 1000 logins | 64.97 | 23.64 | 0.36 |
| EntryIndex.view, "mail" typed, 1000 logins | 45.32 | 18.05 | 0.40 |
| EntryIndex.view, "amber" typed, 1000 logins | 23.46 | 9.20 | 0.39 |
| lock: the end of an EntryIndex, 1000 logins | 228.50 | 19.25 | 0.08 |
| open one letter: a view and siteLabels of its 51 rows, 1000 logins | 41.58 | 28.07 | 0.67 |
| QuickStore.rebuildWith, no memo yet, 1000 logins | 44014.78 | 40374.41 | 0.92 |
| QuickStore.rebuildWith, a memo of all, 1000 logins | 44718.70 | 9721.81 | 0.22 |
| QuickStore.get, 1000 logins | 584.99 | 41.07 | 0.07 |
| QuickStore.find, 1000 logins | 561.72 | 34.13 | 0.06 |
| QuickStore.toBytes, 1000 logins | 827.07 | 387.65 | 0.47 |
| lock: QuickKeyMemo.clear, 1000 logins | 85.95 | 6.37 | 0.07 |
| Vault.unlock and the first reconcile, 10000 logins | 7373833.68 | 926205.11 | 0.13 |
| reconcile again, nothing new, 10000 logins | 280522.42 | 120881.78 | 0.43 |
| lock: the end of a session that has read 10000 logins | 14184.47 | 6118.66 | 0.43 |
| VaultLog.fromBytes, 10000 logins | 25001.12 | 16381.29 | 0.66 |
| VaultLog.toBytes, 10000 logins | 31685.35 | 19872.76 | 0.63 |
| VaultLog.summary, 10000 logins | 5179.33 | 1868.32 | 0.36 |
| VaultLog.sketch, 10000 logins | 6739.09 | 4986.27 | 0.74 |
| VaultLog.fingerprint, 10000 logins | 2360.55 | 1185.47 | 0.50 |
| VaultLog.deltaPartsFor a new device, 10000 logins | 38420.09 | 27129.54 | 0.71 |
| VaultLog.apply to an empty log, 10000 logins | 285777.44 | 77037.57 | 0.27 |
<!-- 10000 logins: the log is 30323448 bytes, the slot's JSON 40435360 -->
| one save: UnlockedVault.sealEntry, 10000 logins | 1068.26 | 612.26 | 0.57 |
| one save: reconcile with one login changed, 10000 logins | 295156.44 | 135043.46 | 0.46 |
| one save: VaultSlot.open, 10000 logins | 81589.17 | 43051.31 | 0.53 |
| one save: VaultSlot.seal, 10000 logins | 91524.70 | 42916.08 | 0.47 |
| one save: entryIndex of the new list, 10000 logins | 31117.01 | 12607.30 | 0.41 |
| one save, all of it, 10000 logins | 489503.56 | 251854.70 | 0.51 |
| EntryIndex.init, 10000 logins | 38819.36 | 24998.35 | 0.64 |
| EntryIndex.view, by name, 10000 logins | 646.33 | 250.70 | 0.39 |
| EntryIndex.view, by date, 10000 logins | 481.81 | 234.36 | 0.49 |
| EntryIndex.view, a search, 10000 logins | 229.45 | 45.64 | 0.20 |
| EntryIndex.view, "a" typed, 10000 logins | 1056.83 | 316.97 | 0.30 |
| EntryIndex.view, "mail" typed, 10000 logins | 754.04 | 256.45 | 0.34 |
| EntryIndex.view, "amber" typed, 10000 logins | 500.17 | 88.31 | 0.18 |
| lock: the end of an EntryIndex, 10000 logins | 2893.00 | 211.85 | 0.07 |
| open one letter: a view and siteLabels of its 634 rows, 10000 logins | 813.51 | 444.30 | 0.55 |
| QuickStore.rebuildWith, no memo yet, 10000 logins | 398477.82 | 396540.66 | 1.00 |
| QuickStore.rebuildWith, a memo of all, 10000 logins | 478704.63 | 139272.82 | 0.29 |
| QuickStore.get, 10000 logins | 7490.00 | 65.70 | 0.01 |
| QuickStore.find, 10000 logins | 7499.49 | 56.43 | 0.01 |
| QuickStore.toBytes, 10000 logins | 10165.00 | 5830.91 | 0.57 |
| lock: QuickKeyMemo.clear, 10000 logins | 1228.16 | 73.80 | 0.06 |
| a session of two devices, both sides | 3592.80 | 2307.99 | 0.64 |
| SecureSession.seal and open, 900 KB | 1705.38 | 1119.16 | 0.66 |
| an SSH signature by two devices: sign, cosign, finish | 2302.27 | 1152.87 | 0.50 |
| sealEmergencyKey | 132967.27 | 132348.28 | 1.00 |
| emergencyGalleryPicture, 1024 x 1024 | 363043.63 | 288416.89 | 0.79 |
| HiddenPicture.hide, 1024 x 1024 | 11682783.51 | 13777256.84 | 1.18 |
| EmergencyKey.fromPicture | 798358.97 | 808915.65 | 1.01 |
