| Call | Rust µs | Blood µs | Blood / Rust |
|---|--:|--:|--:|
| totpCode | 0.36 | 0.26 | 0.72 |
| parseOtpauth | 0.44 | 0.36 | 0.81 |
| generatePassword | 1.30 | 0.45 | 0.35 |
| passwordHealth, 1,000 logins | 36378.27 | 16772.16 | 0.46 |
| loginsCsv, 1,000 logins | 1381.90 | 1255.58 | 0.91 |
| newLogin | 1.24 | 0.99 | 0.80 |
| totpFromSecret | 0.12 | 0.11 | 0.90 |
| normalizeVaultName | 0.06 | 0.04 | 0.70 |
| siteLabels | 0.20 | 0.18 | 0.90 |
| sealFile, 1 MB | 1822.42 | 1206.12 | 0.66 |
| openFile, 1 MB | 1727.18 | 1193.58 | 0.69 |
| planPasswordImport, 1,000 rows | 3039.63 | 2618.09 | 0.86 |
| a device's part of a setup: new, dealing, 3 shares | 1780.70 | 360.10 | 0.20 |
| SetupSession.finalize | 18556.43 | 1868.37 | 0.10 |
| createVaultUnlocked | 1065.86 | 595.15 | 0.56 |
| KeyShare.fromBytes | 173.91 | 138.94 | 0.80 |
| Vault.fromBytes | 2.43 | 1.37 | 0.56 |
| KeyShare.partialUnlock | 1575.81 | 631.35 | 0.40 |
| Vault.unlock | 6198.83 | 2779.79 | 0.45 |
| Vault.sealEntry | 733.16 | 393.14 | 0.54 |
| Vault.unlock and the first reconcile, 1000 logins | 754614.51 | 105885.18 | 0.14 |
| reconcile again, nothing new, 1000 logins | 23199.65 | 7245.25 | 0.31 |
| lock: the end of a session that has read 1000 logins | 1066.40 | 289.83 | 0.27 |
| VaultLog.fromBytes, 1000 logins | 2055.19 | 1592.54 | 0.77 |
| VaultLog.toBytes, 1000 logins | 2423.12 | 884.11 | 0.36 |
| VaultLog.summary, 1000 logins | 331.77 | 128.70 | 0.39 |
| VaultLog.sketch, 1000 logins | 440.47 | 383.15 | 0.87 |
| VaultLog.fingerprint, 1000 logins | 114.02 | 98.35 | 0.86 |
| VaultLog.deltaPartsFor a new device, 1000 logins | 3618.40 | 1365.85 | 0.38 |
| VaultLog.apply to an empty log, 1000 logins | 25102.19 | 5001.67 | 0.20 |
<!-- 1000 logins: the log is 3025956 bytes, the slot's JSON 4038704 -->
| one save: UnlockedVault.sealEntry, 1000 logins | 740.16 | 396.65 | 0.54 |
| one save: reconcile with one login changed, 1000 logins | 30491.77 | 11392.14 | 0.37 |
| one save: VaultSlot.open, 1000 logins | 5055.01 | 2747.61 | 0.54 |
| one save: VaultSlot.seal, 1000 logins | 5350.05 | 2732.57 | 0.51 |
| one save: entryIndex of the new list, 1000 logins | 1971.74 | 1214.99 | 0.62 |
| one save, all of it, 1000 logins | 55526.70 | 23999.45 | 0.43 |
| EntryIndex.init, 1000 logins | 3489.84 | 2116.61 | 0.61 |
| EntryIndex.view, by name, 1000 logins | 52.25 | 27.34 | 0.52 |
| EntryIndex.view, by date, 1000 logins | 46.63 | 33.87 | 0.73 |
| EntryIndex.view, a search, 1000 logins | 18.66 | 9.87 | 0.53 |
| EntryIndex.view, "a" typed, 1000 logins | 76.87 | 29.25 | 0.38 |
| EntryIndex.view, "mail" typed, 1000 logins | 72.93 | 29.23 | 0.40 |
| EntryIndex.view, "amber" typed, 1000 logins | 37.70 | 13.00 | 0.34 |
| lock: the end of an EntryIndex, 1000 logins | 245.43 | 20.38 | 0.08 |
| open one letter: a view and siteLabels of its 51 rows, 1000 logins | 42.15 | 25.44 | 0.60 |
| QuickStore.rebuildWith, no memo yet, 1000 logins | 46127.95 | 41967.30 | 0.91 |
| QuickStore.rebuildWith, a memo of all, 1000 logins | 36389.10 | 8386.56 | 0.23 |
| QuickStore.get, 1000 logins | 492.83 | 30.38 | 0.06 |
| QuickStore.find, 1000 logins | 468.78 | 29.98 | 0.06 |
| QuickStore.toBytes, 1000 logins | 654.60 | 328.40 | 0.50 |
| lock: QuickKeyMemo.clear, 1000 logins | 86.93 | 7.08 | 0.08 |
| Vault.unlock and the first reconcile, 10000 logins | 6690698.62 | 1016941.93 | 0.15 |
| reconcile again, nothing new, 10000 logins | 286942.31 | 123576.84 | 0.43 |
| lock: the end of a session that has read 10000 logins | 14967.88 | 6419.13 | 0.43 |
| VaultLog.fromBytes, 10000 logins | 27032.88 | 19034.48 | 0.70 |
| VaultLog.toBytes, 10000 logins | 31337.66 | 19534.26 | 0.62 |
| VaultLog.summary, 10000 logins | 5315.76 | 1932.80 | 0.36 |
| VaultLog.sketch, 10000 logins | 6875.24 | 5030.54 | 0.73 |
| VaultLog.fingerprint, 10000 logins | 2499.28 | 1219.44 | 0.49 |
| VaultLog.deltaPartsFor a new device, 10000 logins | 40072.69 | 27706.91 | 0.69 |
| VaultLog.apply to an empty log, 10000 logins | 370065.25 | 94026.95 | 0.25 |
<!-- 10000 logins: the log is 30323448 bytes, the slot's JSON 40435360 -->
| one save: UnlockedVault.sealEntry, 10000 logins | 1079.68 | 625.67 | 0.58 |
| one save: reconcile with one login changed, 10000 logins | 301243.36 | 135290.52 | 0.45 |
| one save: VaultSlot.open, 10000 logins | 94976.43 | 56440.72 | 0.59 |
| one save: VaultSlot.seal, 10000 logins | 115842.71 | 61145.46 | 0.53 |
| one save: entryIndex of the new list, 10000 logins | 47303.13 | 18785.18 | 0.40 |
| one save, all of it, 10000 logins | 540951.93 | 267032.92 | 0.49 |
| EntryIndex.init, 10000 logins | 38091.37 | 23312.43 | 0.61 |
| EntryIndex.view, by name, 10000 logins | 742.36 | 312.95 | 0.42 |
| EntryIndex.view, by date, 10000 logins | 613.33 | 270.42 | 0.44 |
| EntryIndex.view, a search, 10000 logins | 283.82 | 50.66 | 0.18 |
| EntryIndex.view, "a" typed, 10000 logins | 1330.53 | 403.52 | 0.30 |
| EntryIndex.view, "mail" typed, 10000 logins | 963.26 | 340.62 | 0.35 |
| EntryIndex.view, "amber" typed, 10000 logins | 579.87 | 112.84 | 0.19 |
| lock: the end of an EntryIndex, 10000 logins | 3555.05 | 192.99 | 0.05 |
| open one letter: a view and siteLabels of its 634 rows, 10000 logins | 813.30 | 403.23 | 0.50 |
| QuickStore.rebuildWith, no memo yet, 10000 logins | 494231.26 | 490481.12 | 0.99 |
| QuickStore.rebuildWith, a memo of all, 10000 logins | 488482.86 | 124078.15 | 0.25 |
| QuickStore.get, 10000 logins | 6384.91 | 53.90 | 0.01 |
| QuickStore.find, 10000 logins | 6359.86 | 46.78 | 0.01 |
| QuickStore.toBytes, 10000 logins | 9051.83 | 5406.33 | 0.60 |
| lock: QuickKeyMemo.clear, 10000 logins | 937.53 | 70.82 | 0.08 |
| a session of two devices, both sides | 3667.12 | 2257.44 | 0.62 |
| SecureSession.seal and open, 900 KB | 1705.96 | 1115.09 | 0.65 |
| an SSH signature by two devices: sign, cosign, finish | 2310.02 | 1160.90 | 0.50 |
| sealEmergencyKey | 130386.02 | 127446.98 | 0.98 |
| emergencyGalleryPicture, 1024 x 1024 | 368791.98 | 296570.22 | 0.80 |
| HiddenPicture.hide, 1024 x 1024 | 12774504.18 | 14065788.85 | 1.10 |
| EmergencyKey.fromPicture | 720101.97 | 727098.71 | 1.01 |
