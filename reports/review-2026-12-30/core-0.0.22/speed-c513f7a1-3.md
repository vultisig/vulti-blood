| Call | Rust µs | Blood µs | Blood / Rust |
|---|--:|--:|--:|
| totpCode | 0.45 | 0.33 | 0.73 |
| parseOtpauth | 0.56 | 0.45 | 0.81 |
| generatePassword | 1.23 | 0.41 | 0.34 |
| passwordHealth, 1,000 logins | 36523.49 | 16794.69 | 0.46 |
| loginsCsv, 1,000 logins | 1690.86 | 1622.21 | 0.96 |
| newLogin | 1.58 | 1.25 | 0.79 |
| totpFromSecret | 0.16 | 0.14 | 0.93 |
| normalizeVaultName | 0.07 | 0.05 | 0.70 |
| siteLabels | 0.20 | 0.20 | 0.98 |
| sealFile, 1 MB | 1420.49 | 925.92 | 0.65 |
| openFile, 1 MB | 1355.45 | 934.62 | 0.69 |
| planPasswordImport, 1,000 rows | 2340.18 | 2087.97 | 0.89 |
| a device's part of a setup: new, dealing, 3 shares | 1397.31 | 276.08 | 0.20 |
| SetupSession.finalize | 18662.70 | 1818.09 | 0.10 |
| createVaultUnlocked | 1039.35 | 565.09 | 0.54 |
| KeyShare.fromBytes | 168.35 | 137.42 | 0.82 |
| Vault.fromBytes | 2.42 | 1.35 | 0.56 |
| KeyShare.partialUnlock | 1566.27 | 614.16 | 0.39 |
| Vault.unlock | 6141.71 | 2696.59 | 0.44 |
| Vault.sealEntry | 728.95 | 384.61 | 0.53 |
| Vault.unlock and the first reconcile, 1000 logins | 743223.40 | 95298.30 | 0.13 |
| reconcile again, nothing new, 1000 logins | 22779.13 | 7030.30 | 0.31 |
| lock: the end of a session that has read 1000 logins | 1054.11 | 303.80 | 0.29 |
| VaultLog.fromBytes, 1000 logins | 1429.67 | 1043.50 | 0.73 |
| VaultLog.toBytes, 1000 logins | 1462.05 | 569.14 | 0.39 |
| VaultLog.summary, 1000 logins | 223.28 | 77.95 | 0.35 |
| VaultLog.sketch, 1000 logins | 440.18 | 383.08 | 0.87 |
| VaultLog.fingerprint, 1000 logins | 105.55 | 92.00 | 0.87 |
| VaultLog.deltaPartsFor a new device, 1000 logins | 1931.79 | 792.05 | 0.41 |
| VaultLog.apply to an empty log, 1000 logins | 19082.61 | 3634.66 | 0.19 |
<!-- 1000 logins: the log is 3025956 bytes, the slot's JSON 4038704 -->
| one save: UnlockedVault.sealEntry, 1000 logins | 584.83 | 309.82 | 0.53 |
| one save: reconcile with one login changed, 1000 logins | 23933.48 | 8772.05 | 0.37 |
| one save: VaultSlot.open, 1000 logins | 4011.62 | 2167.01 | 0.54 |
| one save: VaultSlot.seal, 1000 logins | 4242.25 | 2127.54 | 0.50 |
| one save: entryIndex of the new list, 1000 logins | 1545.10 | 978.03 | 0.63 |
| one save, all of it, 1000 logins | 56639.27 | 24724.76 | 0.44 |
| EntryIndex.init, 1000 logins | 3386.89 | 2087.35 | 0.62 |
| EntryIndex.view, by name, 1000 logins | 28.90 | 16.22 | 0.56 |
| EntryIndex.view, by date, 1000 logins | 27.43 | 20.66 | 0.75 |
| EntryIndex.view, a search, 1000 logins | 10.15 | 5.90 | 0.58 |
| EntryIndex.view, "a" typed, 1000 logins | 62.29 | 21.66 | 0.35 |
| EntryIndex.view, "mail" typed, 1000 logins | 43.75 | 16.84 | 0.39 |
| EntryIndex.view, "amber" typed, 1000 logins | 22.89 | 8.37 | 0.37 |
| lock: the end of an EntryIndex, 1000 logins | 215.66 | 18.80 | 0.09 |
| open one letter: a view and siteLabels of its 51 rows, 1000 logins | 41.37 | 26.35 | 0.64 |
| QuickStore.rebuildWith, no memo yet, 1000 logins | 45850.72 | 42035.96 | 0.92 |
| QuickStore.rebuildWith, a memo of all, 1000 logins | 35617.93 | 8062.67 | 0.23 |
| QuickStore.get, 1000 logins | 473.39 | 29.25 | 0.06 |
| QuickStore.find, 1000 logins | 456.60 | 27.09 | 0.06 |
| QuickStore.toBytes, 1000 logins | 676.69 | 321.98 | 0.48 |
| lock: QuickKeyMemo.clear, 1000 logins | 86.52 | 6.48 | 0.07 |
| Vault.unlock and the first reconcile, 10000 logins | 6843786.65 | 926851.65 | 0.14 |
| reconcile again, nothing new, 10000 logins | 275642.93 | 126014.16 | 0.46 |
| lock: the end of a session that has read 10000 logins | 13990.37 | 6263.36 | 0.45 |
| VaultLog.fromBytes, 10000 logins | 21179.58 | 14286.75 | 0.67 |
| VaultLog.toBytes, 10000 logins | 27830.43 | 17455.99 | 0.63 |
| VaultLog.summary, 10000 logins | 4924.87 | 1768.52 | 0.36 |
| VaultLog.sketch, 10000 logins | 6441.49 | 4688.03 | 0.73 |
| VaultLog.fingerprint, 10000 logins | 2333.89 | 1154.96 | 0.49 |
| VaultLog.deltaPartsFor a new device, 10000 logins | 36754.94 | 26191.68 | 0.71 |
| VaultLog.apply to an empty log, 10000 logins | 253078.90 | 68520.94 | 0.27 |
<!-- 10000 logins: the log is 30323448 bytes, the slot's JSON 40435360 -->
| one save: UnlockedVault.sealEntry, 10000 logins | 961.27 | 557.58 | 0.58 |
| one save: reconcile with one login changed, 10000 logins | 267348.66 | 119702.28 | 0.45 |
| one save: VaultSlot.open, 10000 logins | 67928.35 | 35538.65 | 0.52 |
| one save: VaultSlot.seal, 10000 logins | 74173.23 | 35772.88 | 0.48 |
| one save: entryIndex of the new list, 10000 logins | 29678.33 | 11888.05 | 0.40 |
| one save, all of it, 10000 logins | 508533.77 | 255294.87 | 0.50 |
| EntryIndex.init, 10000 logins | 42574.35 | 26285.36 | 0.62 |
| EntryIndex.view, by name, 10000 logins | 790.37 | 315.20 | 0.40 |
| EntryIndex.view, by date, 10000 logins | 590.17 | 273.92 | 0.46 |
| EntryIndex.view, a search, 10000 logins | 269.17 | 52.68 | 0.20 |
| EntryIndex.view, "a" typed, 10000 logins | 1320.09 | 381.96 | 0.29 |
| EntryIndex.view, "mail" typed, 10000 logins | 945.70 | 352.92 | 0.37 |
| EntryIndex.view, "amber" typed, 10000 logins | 617.48 | 110.99 | 0.18 |
| lock: the end of an EntryIndex, 10000 logins | 3528.02 | 184.76 | 0.05 |
| open one letter: a view and siteLabels of its 634 rows, 10000 logins | 1039.88 | 565.57 | 0.54 |
| QuickStore.rebuildWith, no memo yet, 10000 logins | 459466.36 | 431282.68 | 0.94 |
| QuickStore.rebuildWith, a memo of all, 10000 logins | 396651.80 | 119591.78 | 0.30 |
| QuickStore.get, 10000 logins | 6551.53 | 54.68 | 0.01 |
| QuickStore.find, 10000 logins | 6465.26 | 48.29 | 0.01 |
| QuickStore.toBytes, 10000 logins | 9338.23 | 4520.02 | 0.48 |
| lock: QuickKeyMemo.clear, 10000 logins | 1027.82 | 68.57 | 0.07 |
| a session of two devices, both sides | 3473.46 | 2157.11 | 0.62 |
| SecureSession.seal and open, 900 KB | 1610.25 | 1095.78 | 0.68 |
| an SSH signature by two devices: sign, cosign, finish | 2217.47 | 1090.09 | 0.49 |
| sealEmergencyKey | 124402.07 | 121172.98 | 0.97 |
| emergencyGalleryPicture, 1024 x 1024 | 344097.72 | 270500.50 | 0.79 |
| HiddenPicture.hide, 1024 x 1024 | 11455467.35 | 13713590.82 | 1.20 |
| EmergencyKey.fromPicture | 628088.39 | 669726.92 | 1.07 |
