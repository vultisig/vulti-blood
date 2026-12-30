| Call | Rust µs | Blood µs | Blood / Rust |
|---|--:|--:|--:|
| totpCode | 0.44 | 0.32 | 0.73 |
| parseOtpauth | 0.55 | 0.45 | 0.81 |
| generatePassword | 1.32 | 0.45 | 0.34 |
| passwordHealth, 1,000 logins | 36917.39 | 16971.13 | 0.46 |
| loginsCsv, 1,000 logins | 1711.62 | 1623.47 | 0.95 |
| newLogin | 1.58 | 1.24 | 0.79 |
| totpFromSecret | 0.15 | 0.14 | 0.90 |
| normalizeVaultName | 0.07 | 0.07 | 0.96 |
| siteLabels | 0.20 | 0.18 | 0.90 |
| sealFile, 1 MB | 1811.58 | 1198.42 | 0.66 |
| openFile, 1 MB | 1738.49 | 1195.46 | 0.69 |
| planPasswordImport, 1,000 rows | 3039.58 | 2603.82 | 0.86 |
| a device's part of a setup: new, dealing, 3 shares | 1777.60 | 360.79 | 0.20 |
| SetupSession.finalize | 18644.77 | 1859.83 | 0.10 |
| createVaultUnlocked | 1070.68 | 597.29 | 0.56 |
| KeyShare.fromBytes | 170.40 | 139.09 | 0.82 |
| Vault.fromBytes | 2.44 | 1.36 | 0.56 |
| KeyShare.partialUnlock | 1557.90 | 620.31 | 0.40 |
| Vault.unlock | 6259.46 | 2777.50 | 0.44 |
| Vault.sealEntry | 757.31 | 399.78 | 0.53 |
| Vault.unlock and the first reconcile, 1000 logins | 797575.55 | 105707.51 | 0.13 |
| reconcile again, nothing new, 1000 logins | 22844.22 | 6977.58 | 0.31 |
| lock: the end of a session that has read 1000 logins | 1030.02 | 329.18 | 0.32 |
| VaultLog.fromBytes, 1000 logins | 1307.81 | 854.92 | 0.65 |
| VaultLog.toBytes, 1000 logins | 1183.46 | 461.19 | 0.39 |
| VaultLog.summary, 1000 logins | 169.28 | 59.54 | 0.35 |
| VaultLog.sketch, 1000 logins | 344.88 | 299.27 | 0.87 |
| VaultLog.fingerprint, 1000 logins | 102.83 | 88.93 | 0.86 |
| VaultLog.deltaPartsFor a new device, 1000 logins | 2577.81 | 996.15 | 0.39 |
| VaultLog.apply to an empty log, 1000 logins | 24711.16 | 4910.22 | 0.20 |
<!-- 1000 logins: the log is 3025956 bytes, the slot's JSON 4038704 -->
| one save: UnlockedVault.sealEntry, 1000 logins | 749.30 | 403.43 | 0.54 |
| one save: reconcile with one login changed, 1000 logins | 29746.99 | 10899.06 | 0.37 |
| one save: VaultSlot.open, 1000 logins | 5037.64 | 2696.20 | 0.54 |
| one save: VaultSlot.seal, 1000 logins | 5225.62 | 2646.33 | 0.51 |
| one save: entryIndex of the new list, 1000 logins | 1574.03 | 941.12 | 0.60 |
| one save, all of it, 1000 logins | 56614.84 | 24435.92 | 0.43 |
| EntryIndex.init, 1000 logins | 3417.79 | 2077.05 | 0.61 |
| EntryIndex.view, by name, 1000 logins | 30.78 | 18.21 | 0.59 |
| EntryIndex.view, by date, 1000 logins | 27.51 | 24.76 | 0.90 |
| EntryIndex.view, a search, 1000 logins | 10.45 | 6.50 | 0.62 |
| EntryIndex.view, "a" typed, 1000 logins | 64.28 | 23.55 | 0.37 |
| EntryIndex.view, "mail" typed, 1000 logins | 46.22 | 18.13 | 0.39 |
| EntryIndex.view, "amber" typed, 1000 logins | 22.78 | 9.03 | 0.40 |
| lock: the end of an EntryIndex, 1000 logins | 232.53 | 18.61 | 0.08 |
| open one letter: a view and siteLabels of its 51 rows, 1000 logins | 47.62 | 28.86 | 0.61 |
| QuickStore.rebuildWith, no memo yet, 1000 logins | 48541.47 | 48538.84 | 1.00 |
| QuickStore.rebuildWith, a memo of all, 1000 logins | 46679.26 | 10428.63 | 0.22 |
| QuickStore.get, 1000 logins | 648.11 | 42.18 | 0.07 |
| QuickStore.find, 1000 logins | 682.87 | 42.69 | 0.06 |
| QuickStore.toBytes, 1000 logins | 1193.26 | 552.44 | 0.46 |
| lock: QuickKeyMemo.clear, 1000 logins | 90.53 | 7.10 | 0.08 |
| Vault.unlock and the first reconcile, 10000 logins | 9149076.36 | 1024731.07 | 0.11 |
| reconcile again, nothing new, 10000 logins | 282671.59 | 120775.30 | 0.43 |
| lock: the end of a session that has read 10000 logins | 14610.01 | 6652.19 | 0.46 |
| VaultLog.fromBytes, 10000 logins | 29607.41 | 22169.57 | 0.75 |
| VaultLog.toBytes, 10000 logins | 33435.41 | 20773.50 | 0.62 |
| VaultLog.summary, 10000 logins | 5395.10 | 1949.06 | 0.36 |
| VaultLog.sketch, 10000 logins | 6812.88 | 5049.32 | 0.74 |
| VaultLog.fingerprint, 10000 logins | 2425.74 | 1220.37 | 0.50 |
| VaultLog.deltaPartsFor a new device, 10000 logins | 41539.91 | 29159.80 | 0.70 |
| VaultLog.apply to an empty log, 10000 logins | 279449.14 | 74820.43 | 0.27 |
<!-- 10000 logins: the log is 30323448 bytes, the slot's JSON 40435360 -->
| one save: UnlockedVault.sealEntry, 10000 logins | 1060.86 | 612.42 | 0.58 |
| one save: reconcile with one login changed, 10000 logins | 300117.28 | 135368.88 | 0.45 |
| one save: VaultSlot.open, 10000 logins | 80650.76 | 42328.56 | 0.52 |
| one save: VaultSlot.seal, 10000 logins | 92798.19 | 42327.78 | 0.46 |
| one save: entryIndex of the new list, 10000 logins | 31884.81 | 12433.72 | 0.39 |
| one save, all of it, 10000 logins | 537904.13 | 278039.03 | 0.52 |
| EntryIndex.init, 10000 logins | 49717.48 | 29955.69 | 0.60 |
| EntryIndex.view, by name, 10000 logins | 791.15 | 319.99 | 0.40 |
| EntryIndex.view, by date, 10000 logins | 587.42 | 273.02 | 0.46 |
| EntryIndex.view, a search, 10000 logins | 273.45 | 53.39 | 0.20 |
| EntryIndex.view, "a" typed, 10000 logins | 1040.67 | 316.52 | 0.30 |
| EntryIndex.view, "mail" typed, 10000 logins | 742.70 | 267.09 | 0.36 |
| EntryIndex.view, "amber" typed, 10000 logins | 492.20 | 87.02 | 0.18 |
| lock: the end of an EntryIndex, 10000 logins | 3672.25 | 230.68 | 0.06 |
| open one letter: a view and siteLabels of its 634 rows, 10000 logins | 883.12 | 426.99 | 0.48 |
| QuickStore.rebuildWith, no memo yet, 10000 logins | 502675.14 | 496627.79 | 0.99 |
| QuickStore.rebuildWith, a memo of all, 10000 logins | 509529.62 | 143700.12 | 0.28 |
| QuickStore.get, 10000 logins | 7496.57 | 63.16 | 0.01 |
| QuickStore.find, 10000 logins | 7411.09 | 55.33 | 0.01 |
| QuickStore.toBytes, 10000 logins | 10978.25 | 7193.34 | 0.66 |
| lock: QuickKeyMemo.clear, 10000 logins | 1410.40 | 85.55 | 0.06 |
| a session of two devices, both sides | 3638.90 | 2342.00 | 0.64 |
| SecureSession.seal and open, 900 KB | 1705.22 | 1119.35 | 0.66 |
| an SSH signature by two devices: sign, cosign, finish | 2306.30 | 1142.07 | 0.50 |
| sealEmergencyKey | 131803.78 | 137722.78 | 1.04 |
| emergencyGalleryPicture, 1024 x 1024 | 405511.72 | 363323.51 | 0.90 |
| HiddenPicture.hide, 1024 x 1024 | 11958166.43 | 13682395.57 | 1.14 |
| EmergencyKey.fromPicture | 705780.82 | 736904.44 | 1.04 |
