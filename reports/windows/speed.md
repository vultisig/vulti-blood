# Speed on Windows, beside the Rust

Build 4450, 1 January 2027, [run 53091129501](https://github.com/vultisig/vulti-blood/actions/runs/53091129501), step `speed` of `checks/windows/runner.sh`: each call by the core of this app and by the released app's Rust, one after the other on one
machine of GitHub's. x64: AMD EPYC 9V74; ARM: Cobalt 100. µs. The last column of each is Blood / Rust: below 1 is faster. What ships is the first column pair (any x86-64-v2 PC); AVX2 is the same core for newer PCs, which does not ship.
One run on a shared machine: a few per cent are noise, and so may a single odd line be.

89 calls. Slower than the Rust: on x64 KeyShare.fromBytes 1.03, EntryIndex.view, "mail" typed, 1000 logins 1.35, sealEmergencyKey 1.02 (with AVX2: KeyShare.fromBytes 1.02, sealEmergencyKey 1.08); on ARM VaultLog.fromBytes, 1000 logins 1.36, emergencyGalleryPicture, 1024 x 1024 1.09. In the middle 0.53 and 0.47. Before, as the production ledger has it: newLogin 1.73, EntryIndex.view 1.38.

| Call | x64 Rust | x64 Blood | ratio | with AVX2, ratio | ARM Rust | ARM Blood | ratio |
|---|--:|--:|--:|--:|--:|--:|--:|
| totpCode | 0.49 | 0.28 | 0.57 | 0.58 | 0.72 | 0.48 | 0.67 |
| parseOtpauth | 0.84 | 0.39 | 0.46 | 0.54 | 0.69 | 0.41 | 0.59 |
| generatePassword | 0.23 | 0.20 | 0.88 | 0.82 | 0.26 | 0.23 | 0.89 |
| passwordHealth, 1,000 logins | 34586.40 | 19267.90 | 0.56 | 0.55 | 27953.00 | 21998.50 | 0.79 |
| loginsCsv, 1,000 logins | 2158.45 | 1457.20 | 0.68 | 0.65 | 1381.30 | 1254.30 | 0.91 |
| newLogin | 0.56 | 0.53 | 0.94 | 0.91 | 0.65 | 0.54 | 0.83 |
| totpFromSecret | 0.29 | 0.15 | 0.50 | 0.48 | 0.27 | 0.16 | 0.61 |
| normalizeVaultName | 0.16 | 0.06 | 0.39 | 0.37 | 0.16 | 0.08 | 0.47 |
| siteLabels | 0.33 | 0.19 | 0.59 | 0.58 | 0.34 | 0.26 | 0.76 |
| sealFile, 1 MB | 2055.45 | 1281.90 | 0.62 | 0.45 | 5408.90 | 1686.90 | 0.31 |
| openFile, 1 MB | 1819.95 | 1275.50 | 0.70 | 0.51 | 4915.70 | 1716.00 | 0.35 |
| planPasswordImport, 1,000 rows | 2736.30 | 2602.90 | 0.95 | 0.94 | 2723.75 | 2493.00 | 0.92 |
| a device's part of a setup: new, dealing, 3 shares | 2486.40 | 358.35 | 0.14 | 0.14 | 2571.15 | 376.10 | 0.15 |
| SetupSession.finalize | 26334.50 | 1982.70 | 0.08 | 0.07 | 27056.30 | 2073.20 | 0.08 |
| createVaultUnlocked | 1442.80 | 603.85 | 0.42 | 0.37 | 1520.90 | 682.90 | 0.45 |
| KeyShare.fromBytes | 147.34 | 152.00 | 1.03 | 1.02 | 202.68 | 155.46 | 0.77 |
| Vault.fromBytes | 2.65 | 1.78 | 0.67 | 0.57 | 3.01 | 2.47 | 0.82 |
| KeyShare.partialUnlock | 2300.55 | 657.20 | 0.29 | 0.27 | 2303.95 | 702.15 | 0.30 |
| Vault.unlock | 8418.80 | 2904.90 | 0.35 | 0.32 | 8592.70 | 3148.10 | 0.37 |
| Vault.sealEntry | 1034.25 | 410.27 | 0.40 | 0.37 | 1054.70 | 441.02 | 0.42 |
| Vault.unlock and the first reconcile, 1000 logins | 1046160.10 | 148849.60 | 0.14 | 0.13 | 1083555.70 | 101306.60 | 0.09 |
| reconcile again, nothing new, 1000 logins | 19945.30 | 6663.30 | 0.33 | 0.33 | 19853.40 | 6519.80 | 0.33 |
| lock: the end of a session that has read 1000 logins | 623.30 | 298.50 | 0.48 | 0.50 | 389.90 | 262.00 | 0.67 |
| VaultLog.fromBytes, 1000 logins | 2354.05 | 970.40 | 0.41 | 0.29 | 921.12 | 1250.82 | 1.36 |
| VaultLog.toBytes, 1000 logins | 3318.30 | 672.90 | 0.20 | 0.13 | 2739.95 | 949.00 | 0.35 |
| VaultLog.summary, 1000 logins | 203.98 | 90.76 | 0.44 | 0.43 | 174.25 | 106.79 | 0.61 |
| VaultLog.sketch, 1000 logins | 347.01 | 312.68 | 0.90 | 0.94 | 1032.72 | 322.88 | 0.31 |
| VaultLog.fingerprint, 1000 logins | 89.66 | 83.19 | 0.93 | 0.92 | 323.88 | 88.89 | 0.27 |
| VaultLog.deltaPartsFor a new device, 1000 logins | 4218.40 | 1052.60 | 0.25 | 0.19 | 2125.50 | 1289.75 | 0.61 |
| VaultLog.apply to an empty log, 1000 logins | 23613.40 | 4504.70 | 0.19 | 0.16 | 27978.90 | 4706.50 | 0.17 |
| one save: UnlockedVault.sealEntry, 1000 logins | 1052.60 | 412.10 | 0.39 | 0.36 | 1097.80 | 464.20 | 0.42 |
| one save: reconcile with one login changed, 1000 logins | 27446.90 | 10633.70 | 0.39 | 0.37 | 28553.30 | 10826.50 | 0.38 |
| one save: VaultSlot.open, 1000 logins | 6886.50 | 3662.80 | 0.53 | 0.35 | 11011.40 | 4357.00 | 0.40 |
| one save: VaultSlot.seal, 1000 logins | 8137.80 | 4433.40 | 0.54 | 0.37 | 12550.10 | 5205.20 | 0.41 |
| one save: entryIndex of the new list, 1000 logins | 1457.30 | 905.80 | 0.62 | 0.63 | 1495.50 | 980.40 | 0.66 |
| one save, all of it, 1000 logins | 61787.70 | 26584.70 | 0.43 | 0.37 | 66571.00 | 29653.50 | 0.45 |
| EntryIndex.init, 1000 logins | 2227.30 | 1798.90 | 0.81 | 0.81 | 2157.15 | 1706.90 | 0.79 |
| EntryIndex.view, by name, 1000 logins | 32.01 | 20.58 | 0.64 | 0.49 | 40.90 | 20.53 | 0.50 |
| EntryIndex.view, by date, 1000 logins | 29.17 | 26.42 | 0.91 | 0.71 | 33.56 | 23.52 | 0.70 |
| EntryIndex.view, a search, 1000 logins | 10.83 | 7.50 | 0.69 | 0.50 | 13.09 | 6.72 | 0.51 |
| EntryIndex.view, "a" typed, 1000 logins | 55.10 | 25.00 | 0.45 | 0.37 | 68.20 | 24.60 | 0.36 |
| EntryIndex.view, "mail" typed, 1000 logins | 32.00 | 43.30 | 1.35 | 0.46 | 47.70 | 24.80 | 0.52 |
| EntryIndex.view, "amber" typed, 1000 logins | 20.00 | 16.40 | 0.82 | 0.34 | 22.80 | 10.30 | 0.45 |
| lock: the end of an EntryIndex, 1000 logins | 128.70 | 12.10 | 0.09 | 0.09 | 139.70 | 15.10 | 0.11 |
| open one letter: a view and siteLabels of its 51 rows, 1000 logins | 48.30 | 27.98 | 0.58 | 0.48 | 56.77 | 30.47 | 0.54 |
| QuickStore.rebuildWith, no memo yet, 1000 logins | 53425.70 | 40289.80 | 0.75 | 0.76 | 58239.40 | 39222.80 | 0.67 |
| QuickStore.rebuildWith, a memo of all, 1000 logins | 52803.90 | 8130.50 | 0.15 | 0.15 | 57870.00 | 9571.80 | 0.17 |
| QuickStore.get, 1000 logins | 283.96 | 32.61 | 0.11 | 0.12 | 318.06 | 30.64 | 0.10 |
| QuickStore.find, 1000 logins | 276.85 | 30.39 | 0.11 | 0.12 | 308.97 | 27.89 | 0.09 |
| QuickStore.toBytes, 1000 logins | 1091.47 | 477.15 | 0.44 | 0.41 | 697.20 | 348.06 | 0.50 |
| lock: QuickKeyMemo.clear, 1000 logins | 25.30 | 2.70 | 0.11 | 0.10 | 20.10 | 3.60 | 0.18 |
| Vault.unlock and the first reconcile, 10000 logins | 10394337.20 | 1497391.70 | 0.14 | 0.13 | 10759925.20 | 1025929.30 | 0.10 |
| reconcile again, nothing new, 10000 logins | 228521.60 | 102557.50 | 0.45 | 0.45 | 224903.40 | 106745.50 | 0.47 |
| lock: the end of a session that has read 10000 logins | 6596.20 | 5716.20 | 0.87 | 0.82 | 5286.10 | 3995.00 | 0.76 |
| VaultLog.fromBytes, 10000 logins | 25641.50 | 12837.30 | 0.50 | 0.60 | 15332.50 | 14225.60 | 0.93 |
| VaultLog.toBytes, 10000 logins | 37589.40 | 16543.50 | 0.44 | 0.39 | 27816.10 | 17491.60 | 0.63 |
| VaultLog.summary, 10000 logins | 3009.90 | 1622.40 | 0.54 | 0.52 | 1973.20 | 1304.90 | 0.66 |
| VaultLog.sketch, 10000 logins | 3809.20 | 3658.30 | 0.96 | 0.99 | 11122.50 | 4320.20 | 0.39 |
| VaultLog.fingerprint, 10000 logins | 979.42 | 880.27 | 0.90 | 0.90 | 3570.40 | 1178.10 | 0.33 |
| VaultLog.deltaPartsFor a new device, 10000 logins | 44927.90 | 23033.50 | 0.51 | 0.46 | 32485.90 | 20981.50 | 0.65 |
| VaultLog.apply to an empty log, 10000 logins | 248640.80 | 64441.30 | 0.26 | 0.23 | 285640.50 | 50828.20 | 0.18 |
| one save: UnlockedVault.sealEntry, 10000 logins | 1149.30 | 473.90 | 0.41 | 0.39 | 1231.80 | 566.10 | 0.46 |
| one save: reconcile with one login changed, 10000 logins | 236073.10 | 111800.10 | 0.47 | 0.48 | 231173.60 | 114913.50 | 0.50 |
| one save: VaultSlot.open, 10000 logins | 75849.00 | 45338.50 | 0.60 | 0.40 | 124815.00 | 54820.00 | 0.44 |
| one save: VaultSlot.seal, 10000 logins | 92504.80 | 46041.10 | 0.50 | 0.35 | 131843.40 | 54805.70 | 0.42 |
| one save: entryIndex of the new list, 10000 logins | 16693.50 | 10215.20 | 0.61 | 0.61 | 17021.30 | 10253.20 | 0.60 |
| one save, all of it, 10000 logins | 499645.00 | 253054.70 | 0.51 | 0.42 | 567394.90 | 273575.90 | 0.48 |
| EntryIndex.init, 10000 logins | 32809.70 | 23435.30 | 0.71 | 0.71 | 26788.90 | 24048.50 | 0.90 |
| EntryIndex.view, by name, 10000 logins | 315.92 | 216.26 | 0.68 | 0.55 | 545.11 | 291.56 | 0.53 |
| EntryIndex.view, by date, 10000 logins | 374.89 | 282.97 | 0.75 | 0.63 | 607.97 | 335.07 | 0.55 |
| EntryIndex.view, a search, 10000 logins | 123.49 | 67.09 | 0.54 | 0.37 | 177.63 | 59.87 | 0.34 |
| EntryIndex.view, "a" typed, 10000 logins | 896.10 | 289.00 | 0.32 | 0.27 | 1021.90 | 330.30 | 0.32 |
| EntryIndex.view, "mail" typed, 10000 logins | 582.40 | 533.70 | 0.92 | 0.37 | 674.60 | 299.40 | 0.44 |
| EntryIndex.view, "amber" typed, 10000 logins | 361.50 | 155.20 | 0.43 | 0.17 | 398.00 | 90.40 | 0.23 |
| lock: the end of an EntryIndex, 10000 logins | 1699.80 | 396.20 | 0.23 | 0.24 | 1423.40 | 75.20 | 0.05 |
| open one letter: a view and siteLabels of its 634 rows, 10000 logins | 540.04 | 338.21 | 0.63 | 0.56 | 800.68 | 476.05 | 0.59 |
| QuickStore.rebuildWith, no memo yet, 10000 logins | 556548.80 | 440287.60 | 0.79 | 0.79 | 603306.80 | 422211.40 | 0.70 |
| QuickStore.rebuildWith, a memo of all, 10000 logins | 553298.90 | 117732.80 | 0.21 | 0.20 | 596945.90 | 118209.90 | 0.20 |
| QuickStore.get, 10000 logins | 6505.40 | 50.30 | 0.01 | 0.01 | 3626.70 | 49.10 | 0.01 |
| QuickStore.find, 10000 logins | 5961.40 | 43.50 | 0.01 | 0.01 | 3501.60 | 42.10 | 0.01 |
| QuickStore.toBytes, 10000 logins | 18162.20 | 11621.60 | 0.64 | 0.63 | 15526.90 | 12814.40 | 0.83 |
| lock: QuickKeyMemo.clear, 10000 logins | 737.40 | 22.30 | 0.03 | 0.03 | 263.00 | 18.70 | 0.07 |
| a session of two devices, both sides | 4537.20 | 2587.10 | 0.57 | 0.44 | 5420.50 | 2805.10 | 0.52 |
| SecureSession.seal and open, 900 KB | 1488.97 | 1340.20 | 0.90 | 0.50 | 4219.90 | 1947.00 | 0.46 |
| an SSH signature by two devices: sign, cosign, finish | 2196.95 | 1295.45 | 0.59 | 0.61 | 2806.90 | 1323.15 | 0.47 |
| sealEmergencyKey | 108913.30 | 110877.10 | 1.02 | 1.08 | 336100.20 | 109253.50 | 0.33 |
| emergencyGalleryPicture, 1024 x 1024 | 714566.70 | 473753.70 | 0.66 | 0.55 | 327990.00 | 356597.20 | 1.09 |
| HiddenPicture.hide, 1024 x 1024 | 9219249.20 | 7448986.30 | 0.81 | 0.75 | 7715478.30 | 5701358.60 | 0.74 |
| EmergencyKey.fromPicture | 577769.00 | 490823.00 | 0.85 | 0.76 | 427623.90 | 360179.50 | 0.84 |
