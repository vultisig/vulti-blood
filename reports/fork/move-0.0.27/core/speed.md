mac/differential/examples/speed.rs (speed.sh), 89 rows; Linux x86-64, 4 cores, nothing else running; 2026-12-30 17:45 to 20:04 UTC.
Three rounds, the four libraries in turns (0.0.22 own, 0.0.27 own, 0.0.22 clang, 0.0.27 clang); each cell the median of three; Rust: the median of the six runs beside it (vulti 3f6bfc16, LTO).
0.0.22: blood 0.0.22 (#22a8a91f), library 260e631dcec2f9b1 (clang f9d776e64a1dbce8). 0.0.27: fork 907a23072 (#df019716), library 338f6cceab2924e9 (clang ba221f2d064d4bec). vulti-blood 9c4ad59d.

## Own back end

| Call | Rust µs | Blood 0.0.22 µs | Blood 0.0.27 µs | 0.0.22 / Rust | 0.0.27 / Rust (runs) | 0.0.27 / 0.0.22 |
|---|--:|--:|--:|--:|--:|--:|
| totpCode | 0.48 | 0.42 | 0.42 | 0.88 | 0.86 (0.83 to 0.88) | 1.00 |
| parseOtpauth | 0.60 | 0.64 | 0.64 | 1.08 | 1.09 (1.05 to 1.10) | 1.00 |
| generatePassword | 1.46 | 0.58 | 0.54 | 0.40 | 0.37 (0.37 to 0.38) | 0.93 |
| passwordHealth, 1,000 logins | 44692.46 | 22717.15 | 22636.05 | 0.50 | 0.51 (0.51 to 0.51) | 1.00 |
| loginsCsv, 1,000 logins | 2139.99 | 1963.62 | 1845.57 | 0.96 | 0.91 (0.82 to 0.92) | 0.94 |
| newLogin | 0.92 | 1.70 | 1.51 | 1.83 | 1.74 (1.73 to 1.74) | 0.89 |
| totpFromSecret | 0.20 | 0.22 | 0.22 | 1.10 | 1.16 (1.15 to 1.16) | 1.00 |
| normalizeVaultName | 0.10 | 0.08 | 0.08 | 0.80 | 0.80 (0.78 to 0.89) | 1.00 |
| siteLabels | 0.27 | 0.29 | 0.26 | 1.00 | 1.00 (1.00 to 1.00) | 0.90 |
| sealFile, 1 MB | 2537.77 | 1885.47 | 1736.19 | 0.72 | 0.70 (0.65 to 0.76) | 0.92 |
| openFile, 1 MB | 2459.05 | 1801.94 | 1801.87 | 0.78 | 0.71 (0.67 to 0.73) | 1.00 |
| planPasswordImport, 1,000 rows | 3260.02 | 3505.41 | 3725.76 | 1.13 | 1.11 (1.02 to 1.18) | 1.06 |
| a device's part of a setup: new, dealing, 3 shares | 2758.39 | 449.28 | 464.82 | 0.17 | 0.17 (0.16 to 0.17) | 1.03 |
| SetupSession.finalize | 28303.91 | 2392.45 | 2336.72 | 0.08 | 0.08 (0.08 to 0.09) | 0.98 |
| createVaultUnlocked | 1564.62 | 678.64 | 636.96 | 0.43 | 0.42 (0.40 to 0.42) | 0.94 |
| KeyShare.fromBytes | 176.08 | 184.51 | 177.55 | 1.03 | 1.01 (0.96 to 1.05) | 0.96 |
| Vault.fromBytes | 3.27 | 1.85 | 1.62 | 0.54 | 0.50 (0.46 to 0.52) | 0.88 |
| KeyShare.partialUnlock | 2494.73 | 758.98 | 741.42 | 0.31 | 0.29 (0.29 to 0.30) | 0.98 |
| Vault.unlock | 9171.60 | 3360.30 | 3291.30 | 0.36 | 0.36 (0.35 to 0.36) | 0.98 |
| Vault.sealEntry | 1129.76 | 468.95 | 505.92 | 0.42 | 0.41 (0.40 to 0.44) | 1.08 |
| Vault.unlock and the first reconcile, 1000 logins | 1177138.42 | 164686.79 | 163711.31 | 0.14 | 0.14 (0.12 to 0.14) | 0.99 |
| reconcile again, nothing new, 1000 logins | 29899.35 | 9872.43 | 10710.06 | 0.33 | 0.34 (0.31 to 0.34) | 1.08 |
| lock: the end of a session that has read 1000 logins | 930.53 | 491.37 | 531.27 | 0.56 | 0.57 (0.49 to 0.65) | 1.08 |
| VaultLog.fromBytes, 1000 logins | 2489.90 | 1632.84 | 1823.27 | 0.70 | 0.71 (0.65 to 0.72) | 1.12 |
| VaultLog.toBytes, 1000 logins | 3042.41 | 1033.13 | 1242.82 | 0.36 | 0.38 (0.30 to 0.40) | 1.20 |
| VaultLog.summary, 1000 logins | 281.99 | 105.17 | 112.40 | 0.36 | 0.41 (0.40 to 0.45) | 1.07 |
| VaultLog.sketch, 1000 logins | 543.24 | 454.02 | 489.16 | 0.83 | 0.87 (0.77 to 0.90) | 1.08 |
| VaultLog.fingerprint, 1000 logins | 147.68 | 117.05 | 119.83 | 0.81 | 0.78 (0.74 to 0.79) | 1.02 |
| VaultLog.deltaPartsFor a new device, 1000 logins | 4740.18 | 1567.98 | 1822.52 | 0.36 | 0.35 (0.34 to 0.37) | 1.16 |
| VaultLog.apply to an empty log, 1000 logins | 38151.77 | 7201.46 | 7784.53 | 0.19 | 0.20 (0.20 to 0.21) | 1.08 |
| one save: UnlockedVault.sealEntry, 1000 logins | 1148.40 | 487.93 | 496.32 | 0.43 | 0.42 (0.42 to 0.43) | 1.02 |
| one save: reconcile with one login changed, 1000 logins | 40162.58 | 15855.24 | 15212.76 | 0.40 | 0.38 (0.36 to 0.39) | 0.96 |
| one save: VaultSlot.open, 1000 logins | 6474.49 | 5199.01 | 4352.22 | 0.69 | 0.70 (0.62 to 0.70) | 0.84 |
| one save: VaultSlot.seal, 1000 logins | 7296.93 | 4380.86 | 3875.46 | 0.56 | 0.59 (0.58 to 0.59) | 0.88 |
| one save: entryIndex of the new list, 1000 logins | 2428.61 | 1375.01 | 1329.50 | 0.56 | 0.54 (0.54 to 0.56) | 0.97 |
| one save, all of it, 1000 logins | 70693.97 | 33162.23 | 35795.00 | 0.47 | 0.48 (0.45 to 0.48) | 1.08 |
| EntryIndex.init, 1000 logins | 4853.15 | 2995.39 | 2987.24 | 0.62 | 0.65 (0.60 to 0.65) | 1.00 |
| EntryIndex.view, by name, 1000 logins | 40.32 | 21.68 | 26.24 | 0.55 | 0.61 (0.60 to 0.64) | 1.21 |
| EntryIndex.view, by date, 1000 logins | 36.28 | 25.44 | 29.13 | 0.67 | 0.79 (0.79 to 0.83) | 1.15 |
| EntryIndex.view, a search, 1000 logins | 12.62 | 7.71 | 9.37 | 0.58 | 0.73 (0.69 to 0.75) | 1.22 |
| EntryIndex.view, "a" typed, 1000 logins | 78.67 | 28.25 | 28.98 | 0.35 | 0.38 (0.35 to 0.38) | 1.03 |
| EntryIndex.view, "mail" typed, 1000 logins | 51.80 | 22.31 | 23.92 | 0.44 | 0.45 (0.40 to 0.47) | 1.07 |
| EntryIndex.view, "amber" typed, 1000 logins | 25.49 | 9.59 | 10.89 | 0.38 | 0.43 (0.36 to 0.44) | 1.14 |
| lock: the end of an EntryIndex, 1000 logins | 278.21 | 36.62 | 41.05 | 0.14 | 0.14 (0.14 to 0.15) | 1.12 |
| open one letter: a view and siteLabels of its 51 rows, 1000 logins | 54.68 | 35.25 | 36.26 | 0.63 | 0.67 (0.65 to 0.67) | 1.03 |
| QuickStore.rebuildWith, no memo yet, 1000 logins | 68427.89 | 55470.03 | 56091.58 | 0.82 | 0.83 (0.81 to 0.85) | 1.01 |
| QuickStore.rebuildWith, a memo of all, 1000 logins | 67643.35 | 13187.66 | 14807.19 | 0.20 | 0.20 (0.18 to 0.22) | 1.12 |
| QuickStore.get, 1000 logins | 529.00 | 49.35 | 47.38 | 0.09 | 0.09 (0.09 to 0.09) | 0.96 |
| QuickStore.find, 1000 logins | 512.75 | 45.25 | 46.13 | 0.09 | 0.09 (0.08 to 0.09) | 1.02 |
| QuickStore.toBytes, 1000 logins | 1157.87 | 578.29 | 694.60 | 0.53 | 0.56 (0.44 to 0.57) | 1.20 |
| lock: QuickKeyMemo.clear, 1000 logins | 99.66 | 8.49 | 9.65 | 0.09 | 0.09 (0.07 to 0.10) | 1.14 |
| Vault.unlock and the first reconcile, 10000 logins | 11929813.80 | 1688105.53 | 1554558.16 | 0.14 | 0.12 (0.10 to 0.13) | 0.92 |
| reconcile again, nothing new, 10000 logins | 388598.54 | 181535.48 | 175623.60 | 0.48 | 0.45 (0.44 to 0.50) | 0.97 |
| lock: the end of a session that has read 10000 logins | 17906.74 | 7416.79 | 7153.10 | 0.43 | 0.43 (0.38 to 0.45) | 0.96 |
| VaultLog.fromBytes, 10000 logins | 28498.61 | 25227.98 | 23630.23 | 0.89 | 0.83 (0.82 to 0.85) | 0.94 |
| VaultLog.toBytes, 10000 logins | 44866.99 | 24258.83 | 22344.58 | 0.52 | 0.53 (0.51 to 0.55) | 0.92 |
| VaultLog.summary, 10000 logins | 9073.64 | 3034.58 | 2772.18 | 0.30 | 0.34 (0.33 to 0.34) | 0.91 |
| VaultLog.sketch, 10000 logins | 11664.32 | 7542.60 | 7066.41 | 0.62 | 0.62 (0.61 to 0.63) | 0.94 |
| VaultLog.fingerprint, 10000 logins | 4308.38 | 1932.21 | 1763.26 | 0.41 | 0.42 (0.42 to 0.42) | 0.91 |
| VaultLog.deltaPartsFor a new device, 10000 logins | 61277.40 | 41192.10 | 39186.84 | 0.63 | 0.67 (0.66 to 0.72) | 0.95 |
| VaultLog.apply to an empty log, 10000 logins | 383088.10 | 92646.57 | 88588.89 | 0.24 | 0.24 (0.23 to 0.25) | 0.96 |
| one save: UnlockedVault.sealEntry, 10000 logins | 1635.48 | 892.77 | 848.09 | 0.52 | 0.52 (0.51 to 0.53) | 0.95 |
| one save: reconcile with one login changed, 10000 logins | 400642.45 | 219930.45 | 179454.16 | 0.52 | 0.47 (0.47 to 0.48) | 0.82 |
| one save: VaultSlot.open, 10000 logins | 116948.16 | 53459.30 | 56783.83 | 0.52 | 0.53 (0.46 to 0.54) | 1.06 |
| one save: VaultSlot.seal, 10000 logins | 137587.58 | 56358.50 | 58727.73 | 0.44 | 0.43 (0.39 to 0.45) | 1.04 |
| one save: entryIndex of the new list, 10000 logins | 59073.21 | 15716.27 | 15191.49 | 0.30 | 0.25 (0.23 to 0.31) | 0.97 |
| one save, all of it, 10000 logins | 766375.02 | 389997.24 | 411883.88 | 0.52 | 0.54 (0.53 to 0.54) | 1.06 |
| EntryIndex.init, 10000 logins | 89344.65 | 46841.96 | 45915.07 | 0.55 | 0.52 (0.51 to 0.56) | 0.98 |
| EntryIndex.view, by name, 10000 logins | 1241.81 | 496.23 | 709.93 | 0.49 | 0.56 (0.52 to 0.56) | 1.43 |
| EntryIndex.view, by date, 10000 logins | 944.85 | 385.48 | 517.54 | 0.47 | 0.56 (0.52 to 0.56) | 1.34 |
| EntryIndex.view, a search, 10000 logins | 242.62 | 93.46 | 111.18 | 0.42 | 0.44 (0.42 to 0.45) | 1.19 |
| EntryIndex.view, "a" typed, 10000 logins | 1797.16 | 569.97 | 657.43 | 0.33 | 0.35 (0.30 to 0.36) | 1.15 |
| EntryIndex.view, "mail" typed, 10000 logins | 1041.47 | 405.66 | 452.98 | 0.41 | 0.42 (0.41 to 0.44) | 1.12 |
| EntryIndex.view, "amber" typed, 10000 logins | 521.43 | 112.96 | 127.67 | 0.21 | 0.25 (0.25 to 0.26) | 1.13 |
| lock: the end of an EntryIndex, 10000 logins | 6135.93 | 427.51 | 441.65 | 0.07 | 0.06 (0.06 to 0.07) | 1.03 |
| open one letter: a view and siteLabels of its 634 rows, 10000 logins | 1892.10 | 978.99 | 1335.86 | 0.60 | 0.60 (0.54 to 0.63) | 1.36 |
| QuickStore.rebuildWith, no memo yet, 10000 logins | 742722.43 | 684708.80 | 687281.86 | 0.93 | 0.91 (0.86 to 0.96) | 1.00 |
| QuickStore.rebuildWith, a memo of all, 10000 logins | 752604.88 | 240446.16 | 254012.58 | 0.29 | 0.35 (0.27 to 0.36) | 1.06 |
| QuickStore.get, 10000 logins | 21076.75 | 153.02 | 148.11 | 0.01 | 0.01 (0.01 to 0.01) | 0.97 |
| QuickStore.find, 10000 logins | 20916.58 | 132.72 | 127.93 | 0.01 | 0.01 (0.00 to 0.01) | 0.96 |
| QuickStore.toBytes, 10000 logins | 23971.96 | 15249.88 | 14038.49 | 0.62 | 0.60 (0.58 to 0.61) | 0.92 |
| lock: QuickKeyMemo.clear, 10000 logins | 1839.47 | 127.25 | 151.27 | 0.08 | 0.09 (0.07 to 0.11) | 1.19 |
| a session of two devices, both sides | 5121.76 | 2576.24 | 2561.15 | 0.50 | 0.50 (0.50 to 0.51) | 0.99 |
| SecureSession.seal and open, 900 KB | 1757.73 | 1411.66 | 1449.19 | 0.79 | 0.79 (0.79 to 0.83) | 1.03 |
| an SSH signature by two devices: sign, cosign, finish | 2430.24 | 1562.87 | 1533.34 | 0.63 | 0.63 (0.62 to 0.64) | 0.98 |
| sealEmergencyKey | 156726.23 | 148856.89 | 147299.07 | 0.93 | 0.95 (0.94 to 0.95) | 0.99 |
| emergencyGalleryPicture, 1024 x 1024 | 795324.29 | 654900.52 | 734729.78 | 0.85 | 0.90 (0.70 to 0.90) | 1.12 |
| HiddenPicture.hide, 1024 x 1024 | 19956131.29 | 20821232.74 | 19115311.28 | 1.01 | 1.01 (0.99 to 1.09) | 0.92 |
| EmergencyKey.fromPicture | 1197747.86 | 1159896.24 | 1137276.98 | 0.97 | 0.99 (0.97 to 1.02) | 0.98 |

## clang

| Call | Rust µs | Blood 0.0.22 µs | Blood 0.0.27 µs | 0.0.22 / Rust | 0.0.27 / Rust (runs) | 0.0.27 / 0.0.22 |
|---|--:|--:|--:|--:|--:|--:|
| totpCode | 0.51 | 0.47 | 0.43 | 0.91 | 0.86 (0.83 to 0.90) | 0.91 |
| parseOtpauth | 0.60 | 0.79 | 0.61 | 1.05 | 1.02 (1.00 to 1.07) | 0.77 |
| generatePassword | 1.46 | 0.60 | 0.53 | 0.39 | 0.37 (0.35 to 0.37) | 0.88 |
| passwordHealth, 1,000 logins | 44393.96 | 23101.95 | 22255.21 | 0.51 | 0.51 (0.50 to 0.52) | 0.96 |
| loginsCsv, 1,000 logins | 2154.80 | 2165.64 | 1935.80 | 1.00 | 0.89 (0.88 to 0.93) | 0.89 |
| newLogin | 0.93 | 1.75 | 1.48 | 1.92 | 1.61 (1.59 to 1.62) | 0.85 |
| totpFromSecret | 0.19 | 0.20 | 0.21 | 1.11 | 1.05 (1.05 to 1.11) | 1.05 |
| normalizeVaultName | 0.10 | 0.09 | 0.07 | 0.89 | 0.78 (0.70 to 0.89) | 0.78 |
| siteLabels | 0.27 | 0.26 | 0.26 | 1.00 | 0.96 (0.89 to 1.00) | 1.00 |
| sealFile, 1 MB | 2414.20 | 1677.18 | 1844.05 | 0.72 | 0.73 (0.73 to 0.77) | 1.10 |
| openFile, 1 MB | 2394.86 | 1721.40 | 1854.39 | 0.74 | 0.79 (0.72 to 0.81) | 1.08 |
| planPasswordImport, 1,000 rows | 3211.61 | 3688.61 | 3353.68 | 1.08 | 1.07 (1.06 to 1.08) | 0.91 |
| a device's part of a setup: new, dealing, 3 shares | 2699.29 | 445.84 | 452.67 | 0.16 | 0.17 (0.17 to 0.17) | 1.02 |
| SetupSession.finalize | 28549.85 | 2303.62 | 2306.76 | 0.08 | 0.08 (0.08 to 0.08) | 1.00 |
| createVaultUnlocked | 1552.09 | 648.42 | 660.98 | 0.43 | 0.42 (0.41 to 0.43) | 1.02 |
| KeyShare.fromBytes | 173.78 | 186.14 | 173.37 | 0.98 | 1.02 (0.98 to 1.05) | 0.93 |
| Vault.fromBytes | 3.29 | 1.91 | 1.66 | 0.56 | 0.50 (0.50 to 0.51) | 0.87 |
| KeyShare.partialUnlock | 2467.70 | 729.77 | 737.06 | 0.30 | 0.30 (0.29 to 0.31) | 1.01 |
| Vault.unlock | 9313.10 | 3320.97 | 3277.58 | 0.36 | 0.35 (0.35 to 0.36) | 0.99 |
| Vault.sealEntry | 1154.95 | 500.50 | 484.42 | 0.44 | 0.41 (0.40 to 0.41) | 0.97 |
| Vault.unlock and the first reconcile, 1000 logins | 1168234.17 | 154934.56 | 164775.73 | 0.11 | 0.14 (0.14 to 0.14) | 1.06 |
| reconcile again, nothing new, 1000 logins | 29213.62 | 10207.18 | 9399.02 | 0.34 | 0.33 (0.32 to 0.37) | 0.92 |
| lock: the end of a session that has read 1000 logins | 888.00 | 675.90 | 605.97 | 0.67 | 0.68 (0.66 to 0.69) | 0.90 |
| VaultLog.fromBytes, 1000 logins | 2316.55 | 2792.83 | 1478.60 | 0.75 | 0.70 (0.68 to 0.71) | 0.53 |
| VaultLog.toBytes, 1000 logins | 2934.84 | 1410.56 | 1019.46 | 0.32 | 0.37 (0.34 to 0.39) | 0.72 |
| VaultLog.summary, 1000 logins | 286.69 | 248.94 | 101.13 | 0.38 | 0.38 (0.33 to 0.40) | 0.41 |
| VaultLog.sketch, 1000 logins | 550.54 | 673.04 | 465.39 | 0.83 | 0.85 (0.83 to 0.85) | 0.69 |
| VaultLog.fingerprint, 1000 logins | 141.59 | 167.00 | 116.69 | 0.78 | 0.83 (0.81 to 0.85) | 0.70 |
| VaultLog.deltaPartsFor a new device, 1000 logins | 4781.12 | 2377.99 | 1579.10 | 0.34 | 0.36 (0.35 to 0.39) | 0.66 |
| VaultLog.apply to an empty log, 1000 logins | 37552.82 | 9035.21 | 7434.63 | 0.22 | 0.21 (0.19 to 0.22) | 0.82 |
| one save: UnlockedVault.sealEntry, 1000 logins | 1169.29 | 598.59 | 495.03 | 0.45 | 0.43 (0.43 to 0.43) | 0.83 |
| one save: reconcile with one login changed, 1000 logins | 40136.81 | 22683.42 | 14679.43 | 0.41 | 0.37 (0.37 to 0.40) | 0.65 |
| one save: VaultSlot.open, 1000 logins | 6399.97 | 5646.28 | 4206.43 | 0.70 | 0.69 (0.65 to 0.72) | 0.74 |
| one save: VaultSlot.seal, 1000 logins | 7078.01 | 5710.58 | 3910.28 | 0.64 | 0.58 (0.56 to 0.59) | 0.68 |
| one save: entryIndex of the new list, 1000 logins | 2484.73 | 2239.37 | 1348.33 | 0.58 | 0.54 (0.53 to 0.55) | 0.60 |
| one save, all of it, 1000 logins | 72953.54 | 41924.41 | 35314.07 | 0.48 | 0.49 (0.47 to 0.50) | 0.84 |
| EntryIndex.init, 1000 logins | 5891.52 | 4787.34 | 3025.45 | 0.68 | 0.63 (0.63 to 0.64) | 0.63 |
| EntryIndex.view, by name, 1000 logins | 60.56 | 38.18 | 25.95 | 0.50 | 0.57 (0.57 to 0.58) | 0.68 |
| EntryIndex.view, by date, 1000 logins | 39.36 | 27.95 | 28.25 | 0.73 | 0.77 (0.71 to 0.82) | 1.01 |
| EntryIndex.view, a search, 1000 logins | 19.66 | 12.57 | 8.86 | 0.49 | 0.68 (0.58 to 0.72) | 0.70 |
| EntryIndex.view, "a" typed, 1000 logins | 96.56 | 53.86 | 28.27 | 0.45 | 0.35 (0.34 to 0.52) | 0.52 |
| EntryIndex.view, "mail" typed, 1000 logins | 68.05 | 40.02 | 23.62 | 0.42 | 0.46 (0.44 to 0.47) | 0.59 |
| EntryIndex.view, "amber" typed, 1000 logins | 35.88 | 16.95 | 10.73 | 0.36 | 0.41 (0.41 to 0.47) | 0.63 |
| lock: the end of an EntryIndex, 1000 logins | 292.85 | 42.69 | 38.07 | 0.14 | 0.14 (0.13 to 0.14) | 0.89 |
| open one letter: a view and siteLabels of its 51 rows, 1000 logins | 56.74 | 33.12 | 36.24 | 0.58 | 0.64 (0.63 to 0.67) | 1.09 |
| QuickStore.rebuildWith, no memo yet, 1000 logins | 69445.41 | 55074.42 | 56481.67 | 0.80 | 0.83 (0.81 to 0.83) | 1.03 |
| QuickStore.rebuildWith, a memo of all, 1000 logins | 70078.31 | 16065.25 | 13906.12 | 0.23 | 0.20 (0.20 to 0.23) | 0.87 |
| QuickStore.get, 1000 logins | 587.94 | 49.70 | 52.69 | 0.09 | 0.08 (0.08 to 0.09) | 1.06 |
| QuickStore.find, 1000 logins | 566.22 | 47.03 | 44.78 | 0.09 | 0.08 (0.08 to 0.09) | 0.95 |
| QuickStore.toBytes, 1000 logins | 1285.79 | 631.43 | 795.73 | 0.52 | 0.54 (0.41 to 0.59) | 1.26 |
| lock: QuickKeyMemo.clear, 1000 logins | 116.57 | 10.10 | 9.06 | 0.08 | 0.09 (0.09 to 0.10) | 0.90 |
| Vault.unlock and the first reconcile, 10000 logins | 11486464.23 | 1607223.73 | 1443314.07 | 0.13 | 0.13 (0.12 to 0.14) | 0.90 |
| reconcile again, nothing new, 10000 logins | 369268.30 | 171152.17 | 183623.23 | 0.45 | 0.49 (0.48 to 0.53) | 1.07 |
| lock: the end of a session that has read 10000 logins | 18006.64 | 6480.48 | 7455.01 | 0.40 | 0.41 (0.32 to 0.43) | 1.15 |
| VaultLog.fromBytes, 10000 logins | 26904.39 | 22206.43 | 23210.74 | 0.88 | 0.86 (0.86 to 0.87) | 1.05 |
| VaultLog.toBytes, 10000 logins | 44440.01 | 21295.07 | 23304.97 | 0.50 | 0.50 (0.49 to 0.51) | 1.09 |
| VaultLog.summary, 10000 logins | 7826.09 | 2302.32 | 2757.07 | 0.34 | 0.32 (0.31 to 0.37) | 1.20 |
| VaultLog.sketch, 10000 logins | 11192.60 | 6839.89 | 6749.14 | 0.61 | 0.61 (0.59 to 0.66) | 0.99 |
| VaultLog.fingerprint, 10000 logins | 4135.30 | 1770.52 | 1755.35 | 0.43 | 0.42 (0.41 to 0.43) | 0.99 |
| VaultLog.deltaPartsFor a new device, 10000 logins | 57553.65 | 34224.90 | 40631.37 | 0.62 | 0.69 (0.62 to 0.70) | 1.19 |
| VaultLog.apply to an empty log, 10000 logins | 376368.62 | 83184.57 | 91942.47 | 0.23 | 0.24 (0.24 to 0.25) | 1.11 |
| one save: UnlockedVault.sealEntry, 10000 logins | 1531.13 | 727.11 | 834.69 | 0.50 | 0.52 (0.49 to 0.52) | 1.15 |
| one save: reconcile with one login changed, 10000 logins | 371448.09 | 169453.92 | 185702.64 | 0.47 | 0.49 (0.47 to 0.49) | 1.10 |
| one save: VaultSlot.open, 10000 logins | 95607.99 | 50348.03 | 50012.46 | 0.52 | 0.52 (0.51 to 0.52) | 0.99 |
| one save: VaultSlot.seal, 10000 logins | 113559.59 | 52743.88 | 49648.56 | 0.44 | 0.44 (0.40 to 0.45) | 0.94 |
| one save: entryIndex of the new list, 10000 logins | 47794.36 | 16097.63 | 14315.85 | 0.29 | 0.31 (0.30 to 0.31) | 0.89 |
| one save, all of it, 10000 logins | 699461.14 | 370064.17 | 339507.01 | 0.52 | 0.51 (0.51 to 0.51) | 0.92 |
| EntryIndex.init, 10000 logins | 73965.74 | 40718.77 | 38809.58 | 0.55 | 0.56 (0.53 to 0.57) | 0.95 |
| EntryIndex.view, by name, 10000 logins | 862.21 | 354.61 | 393.21 | 0.45 | 0.47 (0.45 to 0.51) | 1.11 |
| EntryIndex.view, by date, 10000 logins | 696.10 | 373.79 | 404.13 | 0.52 | 0.53 (0.51 to 0.60) | 1.08 |
| EntryIndex.view, a search, 10000 logins | 231.38 | 86.36 | 100.37 | 0.39 | 0.44 (0.42 to 0.44) | 1.16 |
| EntryIndex.view, "a" typed, 10000 logins | 1526.37 | 469.90 | 482.96 | 0.31 | 0.31 (0.31 to 0.33) | 1.03 |
| EntryIndex.view, "mail" typed, 10000 logins | 928.75 | 368.32 | 390.66 | 0.41 | 0.41 (0.38 to 0.42) | 1.06 |
| EntryIndex.view, "amber" typed, 10000 logins | 550.58 | 125.48 | 119.08 | 0.22 | 0.22 (0.22 to 0.23) | 0.95 |
| lock: the end of an EntryIndex, 10000 logins | 4910.90 | 356.72 | 309.78 | 0.07 | 0.07 (0.06 to 0.07) | 0.87 |
| open one letter: a view and siteLabels of its 634 rows, 10000 logins | 1129.16 | 634.80 | 639.90 | 0.56 | 0.59 (0.54 to 0.59) | 1.01 |
| QuickStore.rebuildWith, no memo yet, 10000 logins | 727996.62 | 630792.68 | 614354.22 | 0.87 | 0.87 (0.83 to 0.87) | 0.97 |
| QuickStore.rebuildWith, a memo of all, 10000 logins | 699941.35 | 191877.39 | 177918.70 | 0.28 | 0.26 (0.25 to 0.27) | 0.93 |
| QuickStore.get, 10000 logins | 15047.96 | 125.26 | 127.00 | 0.01 | 0.01 (0.01 to 0.01) | 1.01 |
| QuickStore.find, 10000 logins | 15347.94 | 114.49 | 110.79 | 0.01 | 0.01 (0.01 to 0.01) | 0.97 |
| QuickStore.toBytes, 10000 logins | 17698.17 | 10614.45 | 9755.30 | 0.58 | 0.57 (0.56 to 0.64) | 0.92 |
| lock: QuickKeyMemo.clear, 10000 logins | 1362.11 | 124.68 | 124.26 | 0.08 | 0.10 (0.07 to 0.11) | 1.00 |
| a session of two devices, both sides | 5034.15 | 2564.89 | 2576.51 | 0.49 | 0.52 (0.51 to 0.53) | 1.00 |
| SecureSession.seal and open, 900 KB | 1778.62 | 1434.59 | 1403.70 | 0.82 | 0.78 (0.78 to 0.82) | 0.98 |
| an SSH signature by two devices: sign, cosign, finish | 2399.49 | 1497.81 | 1556.12 | 0.62 | 0.65 (0.62 to 0.67) | 1.04 |
| sealEmergencyKey | 155360.98 | 152808.34 | 159980.54 | 0.99 | 0.99 (0.98 to 1.05) | 1.05 |
| emergencyGalleryPicture, 1024 x 1024 | 811633.98 | 552974.71 | 743178.79 | 0.81 | 0.88 (0.88 to 0.95) | 1.34 |
| HiddenPicture.hide, 1024 x 1024 | 18355415.33 | 19914580.82 | 18677290.81 | 1.07 | 1.03 (1.02 to 1.03) | 0.94 |
| EmergencyKey.fromPicture | 1174441.34 | 1137674.58 | 1081423.52 | 0.95 | 1.00 (0.93 to 1.13) | 0.95 |
