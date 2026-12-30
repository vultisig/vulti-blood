| Call | Rust µs | Blood µs | Blood / Rust |
|---|--:|--:|--:|
| totpCode | 0.46 | 0.34 | 0.74 |
| parseOtpauth | 0.57 | 0.45 | 0.80 |
| generatePassword | 1.31 | 0.45 | 0.34 |
| passwordHealth, 1,000 logins | 36715.52 | 16876.94 | 0.46 |
| loginsCsv, 1,000 logins | 1713.47 | 1629.25 | 0.95 |
| newLogin | 1.59 | 1.26 | 0.79 |
| totpFromSecret | 0.16 | 0.14 | 0.88 |
| normalizeVaultName | 0.07 | 0.05 | 0.70 |
| siteLabels | 0.20 | 0.18 | 0.91 |
| sealFile, 1 MB | 1830.35 | 1209.51 | 0.66 |
| openFile, 1 MB | 1757.10 | 1204.50 | 0.69 |
| planPasswordImport, 1,000 rows | 3048.57 | 2626.02 | 0.86 |
| a device's part of a setup: new, dealing, 3 shares | 1781.82 | 362.93 | 0.20 |
| SetupSession.finalize | 18661.16 | 1842.16 | 0.10 |
| createVaultUnlocked | 1070.38 | 597.19 | 0.56 |
| KeyShare.fromBytes | 169.09 | 138.37 | 0.82 |
| Vault.fromBytes | 2.43 | 1.37 | 0.56 |
| KeyShare.partialUnlock | 1562.92 | 619.79 | 0.40 |
| Vault.unlock | 6184.41 | 2725.16 | 0.44 |
| Vault.sealEntry | 728.39 | 389.08 | 0.53 |
| Vault.unlock and the first reconcile, 1000 logins | 622295.83 | 85885.06 | 0.14 |
| reconcile again, nothing new, 1000 logins | 23028.33 | 7033.80 | 0.31 |
| lock: the end of a session that has read 1000 logins | 1070.72 | 319.53 | 0.30 |
| VaultLog.fromBytes, 1000 logins | 1413.30 | 1048.50 | 0.74 |
| VaultLog.toBytes, 1000 logins | 1460.22 | 574.80 | 0.39 |
| VaultLog.summary, 1000 logins | 214.91 | 76.71 | 0.36 |
| VaultLog.sketch, 1000 logins | 435.73 | 375.55 | 0.86 |
| VaultLog.fingerprint, 1000 logins | 105.58 | 92.62 | 0.88 |
| VaultLog.deltaPartsFor a new device, 1000 logins | 2581.38 | 979.24 | 0.38 |
| VaultLog.apply to an empty log, 1000 logins | 24819.69 | 4993.04 | 0.20 |
<!-- 1000 logins: the log is 3025956 bytes, the slot's JSON 4038704 -->
| one save: UnlockedVault.sealEntry, 1000 logins | 751.89 | 404.18 | 0.54 |
| one save: reconcile with one login changed, 1000 logins | 29841.90 | 11274.33 | 0.38 |
| one save: VaultSlot.open, 1000 logins | 5146.65 | 2730.90 | 0.53 |
| one save: VaultSlot.seal, 1000 logins | 5267.00 | 2702.49 | 0.51 |
| one save: entryIndex of the new list, 1000 logins | 1597.29 | 945.93 | 0.59 |
| one save, all of it, 1000 logins | 46421.87 | 20334.98 | 0.44 |
| EntryIndex.init, 1000 logins | 3502.50 | 2124.68 | 0.61 |
| EntryIndex.view, by name, 1000 logins | 31.23 | 17.22 | 0.55 |
| EntryIndex.view, by date, 1000 logins | 28.31 | 20.33 | 0.72 |
| EntryIndex.view, a search, 1000 logins | 10.51 | 6.15 | 0.59 |
| EntryIndex.view, "a" typed, 1000 logins | 64.56 | 22.21 | 0.34 |
| EntryIndex.view, "mail" typed, 1000 logins | 47.87 | 17.97 | 0.38 |
| EntryIndex.view, "amber" typed, 1000 logins | 22.67 | 8.68 | 0.38 |
| lock: the end of an EntryIndex, 1000 logins | 222.79 | 21.35 | 0.10 |
| open one letter: a view and siteLabels of its 51 rows, 1000 logins | 34.24 | 20.63 | 0.60 |
| QuickStore.rebuildWith, no memo yet, 1000 logins | 49351.93 | 44499.65 | 0.90 |
| QuickStore.rebuildWith, a memo of all, 1000 logins | 49104.22 | 10914.56 | 0.22 |
| QuickStore.get, 1000 logins | 610.26 | 40.81 | 0.07 |
| QuickStore.find, 1000 logins | 597.51 | 39.35 | 0.07 |
| QuickStore.toBytes, 1000 logins | 897.27 | 451.34 | 0.50 |
| lock: QuickKeyMemo.clear, 1000 logins | 79.51 | 6.40 | 0.08 |
| Vault.unlock and the first reconcile, 10000 logins | 7370115.13 | 940012.02 | 0.13 |
| reconcile again, nothing new, 10000 logins | 282078.50 | 122352.46 | 0.43 |
| lock: the end of a session that has read 10000 logins | 14737.32 | 6532.00 | 0.44 |
| VaultLog.fromBytes, 10000 logins | 26872.50 | 18490.33 | 0.69 |
| VaultLog.toBytes, 10000 logins | 33276.48 | 20109.37 | 0.60 |
| VaultLog.summary, 10000 logins | 5396.33 | 1910.92 | 0.35 |
| VaultLog.sketch, 10000 logins | 7042.98 | 5175.40 | 0.73 |
| VaultLog.fingerprint, 10000 logins | 2496.87 | 1235.41 | 0.49 |
| VaultLog.deltaPartsFor a new device, 10000 logins | 40130.04 | 28543.00 | 0.71 |
| VaultLog.apply to an empty log, 10000 logins | 271672.12 | 71768.48 | 0.26 |
<!-- 10000 logins: the log is 30323448 bytes, the slot's JSON 40435360 -->
| one save: UnlockedVault.sealEntry, 10000 logins | 1054.23 | 594.68 | 0.56 |
| one save: reconcile with one login changed, 10000 logins | 293967.60 | 129388.28 | 0.44 |
| one save: VaultSlot.open, 10000 logins | 79488.19 | 42210.38 | 0.53 |
| one save: VaultSlot.seal, 10000 logins | 90631.11 | 42077.98 | 0.46 |
| one save: entryIndex of the new list, 10000 logins | 31307.82 | 11869.40 | 0.38 |
| one save, all of it, 10000 logins | 533945.45 | 270250.16 | 0.51 |
| EntryIndex.init, 10000 logins | 48475.48 | 29297.02 | 0.60 |
| EntryIndex.view, by name, 10000 logins | 818.40 | 317.64 | 0.39 |
| EntryIndex.view, by date, 10000 logins | 647.79 | 290.98 | 0.45 |
| EntryIndex.view, a search, 10000 logins | 292.59 | 58.99 | 0.20 |
| EntryIndex.view, "a" typed, 10000 logins | 1366.02 | 399.88 | 0.29 |
| EntryIndex.view, "mail" typed, 10000 logins | 953.30 | 375.71 | 0.39 |
| EntryIndex.view, "amber" typed, 10000 logins | 627.85 | 111.83 | 0.18 |
| lock: the end of an EntryIndex, 10000 logins | 3566.86 | 238.69 | 0.07 |
| open one letter: a view and siteLabels of its 634 rows, 10000 logins | 1094.69 | 555.17 | 0.51 |
| QuickStore.rebuildWith, no memo yet, 10000 logins | 489862.45 | 477193.60 | 0.97 |
| QuickStore.rebuildWith, a memo of all, 10000 logins | 394805.96 | 114033.88 | 0.29 |
| QuickStore.get, 10000 logins | 7019.87 | 60.12 | 0.01 |
| QuickStore.find, 10000 logins | 7027.47 | 54.03 | 0.01 |
| QuickStore.toBytes, 10000 logins | 9502.65 | 5290.45 | 0.56 |
| lock: QuickKeyMemo.clear, 10000 logins | 976.09 | 64.34 | 0.07 |
| a session of two devices, both sides | 3296.11 | 2017.02 | 0.61 |
| SecureSession.seal and open, 900 KB | 1602.09 | 1061.58 | 0.66 |
| an SSH signature by two devices: sign, cosign, finish | 2198.01 | 1082.68 | 0.49 |
| sealEmergencyKey | 122483.50 | 122401.77 | 1.00 |
| emergencyGalleryPicture, 1024 x 1024 | 341063.79 | 276122.74 | 0.81 |
| HiddenPicture.hide, 1024 x 1024 | 11555418.00 | 13328856.98 | 1.15 |
| EmergencyKey.fromPicture | 681014.79 | 708063.02 | 1.04 |
