# Every row, main 0cd6dad7, own back end: 0.0.22 (#22a8a91f) beside 0.0.27 (565f42c7b, #a0f86f39)

Linux x86-64, Xeon 2.60 GHz, nothing else running, 5 runs in turns, medians; 31 December 2026. Runs: speed-runs-main/.

| Call | Rust µs | Blood 0.0.22 µs | Blood 0.0.27 µs | 0.0.22 / Rust | 0.0.27 / Rust (runs) | 0.0.27 / 0.0.22 |
|---|--:|--:|--:|--:|--:|--:|
| totpCode | 0.47 | 0.40 | 0.43 | 0.87 | 0.88 (0.86 to 0.89) | 1.07 |
| parseOtpauth | 0.58 | 0.62 | 0.66 | 1.11 | 1.12 (1.10 to 1.12) | 1.06 |
| generatePassword | 1.39 | 0.52 | 0.55 | 0.38 | 0.39 (0.38 to 0.40) | 1.06 |
| passwordHealth, 1,000 logins | 40545.01 | 20713.16 | 20828.78 | 0.51 | 0.51 (0.51 to 0.52) | 1.01 |
| loginsCsv, 1,000 logins | 1943.70 | 1836.92 | 1858.01 | 1.00 | 0.94 (0.87 to 0.95) | 1.01 |
| newLogin | 0.87 | 1.63 | 1.50 | 1.93 | 1.72 (1.70 to 1.75) | 0.92 |
| totpFromSecret | 0.18 | 0.20 | 0.22 | 1.11 | 1.22 (1.10 to 1.22) | 1.10 |
| normalizeVaultName | 0.09 | 0.07 | 0.08 | 0.78 | 0.89 (0.89 to 0.89) | 1.14 |
| siteLabels | 0.27 | 0.26 | 0.28 | 1.04 | 1.04 (0.97 to 1.04) | 1.08 |
| sealFile, 1 MB | 2092.72 | 1598.40 | 1441.38 | 0.76 | 0.69 (0.65 to 0.70) | 0.90 |
| openFile, 1 MB | 2116.38 | 1619.58 | 1673.88 | 0.78 | 0.80 (0.79 to 0.87) | 1.03 |
| planPasswordImport, 1,000 rows | 3035.55 | 3306.84 | 3128.28 | 1.15 | 1.00 (0.98 to 1.04) | 0.95 |
| a device's part of a setup: new, dealing, 3 shares | 2568.34 | 453.59 | 408.02 | 0.18 | 0.16 (0.16 to 0.16) | 0.90 |
| SetupSession.finalize | 26394.68 | 2216.87 | 2186.25 | 0.08 | 0.08 (0.08 to 0.08) | 0.99 |
| createVaultUnlocked | 1472.05 | 622.64 | 638.05 | 0.43 | 0.43 (0.41 to 0.43) | 1.02 |
| KeyShare.fromBytes | 166.50 | 165.36 | 168.80 | 1.00 | 1.01 (0.97 to 1.02) | 1.02 |
| Vault.fromBytes | 3.23 | 1.66 | 1.68 | 0.53 | 0.50 (0.49 to 0.52) | 1.01 |
| KeyShare.partialUnlock | 2299.39 | 696.53 | 707.66 | 0.30 | 0.31 (0.30 to 0.31) | 1.02 |
| Vault.unlock | 8442.19 | 3068.49 | 3044.39 | 0.36 | 0.36 (0.36 to 0.36) | 0.99 |
| Vault.sealEntry | 1065.64 | 433.50 | 448.13 | 0.42 | 0.42 (0.42 to 0.42) | 1.03 |
| Vault.unlock and the first reconcile, 1000 logins | 1057211.82 | 103161.15 | 104464.44 | 0.10 | 0.10 (0.10 to 0.13) | 1.01 |
| reconcile again, nothing new, 1000 logins | 26998.01 | 8265.13 | 8406.14 | 0.31 | 0.31 (0.30 to 0.32) | 1.02 |
| lock: the end of a session that has read 1000 logins | 784.26 | 403.92 | 463.22 | 0.51 | 0.59 (0.43 to 0.59) | 1.15 |
| VaultLog.fromBytes, 1000 logins | 1659.24 | 1255.77 | 1151.60 | 0.71 | 0.72 (0.68 to 0.72) | 0.92 |
| VaultLog.toBytes, 1000 logins | 2503.40 | 808.64 | 860.80 | 0.33 | 0.34 (0.33 to 0.38) | 1.06 |
| VaultLog.summary, 1000 logins | 248.00 | 96.63 | 99.63 | 0.40 | 0.40 (0.31 to 0.41) | 1.03 |
| VaultLog.sketch, 1000 logins | 492.75 | 410.32 | 440.04 | 0.84 | 0.88 (0.87 to 0.89) | 1.07 |
| VaultLog.fingerprint, 1000 logins | 130.35 | 107.98 | 114.49 | 0.85 | 0.88 (0.82 to 0.88) | 1.06 |
| VaultLog.deltaPartsFor a new device, 1000 logins | 3890.69 | 1306.24 | 1612.94 | 0.34 | 0.39 (0.37 to 0.42) | 1.23 |
| VaultLog.apply to an empty log, 1000 logins | 33753.56 | 6184.00 | 6321.35 | 0.19 | 0.19 (0.18 to 0.19) | 1.02 |
| one save: UnlockedVault.sealEntry, 1000 logins | 1133.86 | 458.92 | 476.49 | 0.43 | 0.41 (0.40 to 0.43) | 1.04 |
| one save: reconcile with one login changed, 1000 logins | 35871.39 | 12188.56 | 13004.30 | 0.34 | 0.36 (0.36 to 0.37) | 1.07 |
| one save: VaultSlot.open, 1000 logins | 5585.70 | 3520.82 | 3735.50 | 0.66 | 0.65 (0.61 to 0.73) | 1.06 |
| one save: VaultSlot.seal, 1000 logins | 6181.00 | 3289.04 | 3514.00 | 0.57 | 0.56 (0.55 to 0.57) | 1.07 |
| one save: entryIndex of the new list, 1000 logins | 2172.80 | 1259.69 | 1436.44 | 0.59 | 0.65 (0.65 to 0.68) | 1.14 |
| one save, all of it, 1000 logins | 65788.71 | 29275.14 | 28558.81 | 0.44 | 0.44 (0.43 to 0.48) | 0.98 |
| EntryIndex.init, 1000 logins | 3619.78 | 2430.32 | 2468.62 | 0.71 | 0.65 (0.62 to 0.69) | 1.02 |
| EntryIndex.view, by name, 1000 logins | 37.42 | 21.16 | 25.69 | 0.58 | 0.67 (0.64 to 0.69) | 1.21 |
| EntryIndex.view, by date, 1000 logins | 33.71 | 24.60 | 29.72 | 0.76 | 0.87 (0.83 to 0.88) | 1.21 |
| EntryIndex.view, a search, 1000 logins | 12.28 | 7.54 | 9.52 | 0.62 | 0.77 (0.73 to 0.78) | 1.26 |
| EntryIndex.view, "a" typed, 1000 logins | 77.37 | 28.10 | 30.68 | 0.38 | 0.39 (0.37 to 0.39) | 1.09 |
| EntryIndex.view, "mail" typed, 1000 logins | 49.39 | 21.12 | 24.29 | 0.45 | 0.48 (0.46 to 0.48) | 1.15 |
| EntryIndex.view, "amber" typed, 1000 logins | 24.58 | 9.54 | 11.64 | 0.39 | 0.46 (0.44 to 0.48) | 1.22 |
| lock: the end of an EntryIndex, 1000 logins | 225.45 | 28.86 | 30.82 | 0.13 | 0.14 (0.11 to 0.14) | 1.07 |
| open one letter: a view and siteLabels of its 51 rows, 1000 logins | 51.13 | 32.27 | 37.73 | 0.66 | 0.72 (0.67 to 0.73) | 1.17 |
| QuickStore.rebuildWith, no memo yet, 1000 logins | 63042.49 | 50976.36 | 51449.75 | 0.80 | 0.81 (0.80 to 0.82) | 1.01 |
| QuickStore.rebuildWith, a memo of all, 1000 logins | 62546.68 | 11984.85 | 12221.85 | 0.19 | 0.20 (0.19 to 0.20) | 1.02 |
| QuickStore.get, 1000 logins | 470.61 | 44.44 | 47.78 | 0.09 | 0.10 (0.09 to 0.10) | 1.08 |
| QuickStore.find, 1000 logins | 461.43 | 40.11 | 42.31 | 0.09 | 0.09 (0.09 to 0.09) | 1.05 |
| QuickStore.toBytes, 1000 logins | 1068.55 | 501.51 | 541.99 | 0.46 | 0.49 (0.47 to 0.56) | 1.08 |
| lock: QuickKeyMemo.clear, 1000 logins | 91.83 | 7.34 | 7.48 | 0.08 | 0.08 (0.07 to 0.09) | 1.02 |
| Vault.unlock and the first reconcile, 10000 logins | 10569295.99 | 1069878.83 | 1082910.90 | 0.10 | 0.10 (0.10 to 0.11) | 1.01 |
| reconcile again, nothing new, 10000 logins | 324535.88 | 145193.82 | 144063.10 | 0.45 | 0.44 (0.44 to 0.47) | 0.99 |
| lock: the end of a session that has read 10000 logins | 13092.18 | 5875.48 | 6128.47 | 0.44 | 0.49 (0.46 to 0.50) | 1.04 |
| VaultLog.fromBytes, 10000 logins | 23461.72 | 20777.52 | 19234.38 | 0.87 | 0.83 (0.83 to 0.88) | 0.93 |
| VaultLog.toBytes, 10000 logins | 39114.15 | 19117.52 | 19412.36 | 0.49 | 0.50 (0.47 to 0.63) | 1.02 |
| VaultLog.summary, 10000 logins | 5739.52 | 2202.19 | 2238.89 | 0.39 | 0.39 (0.33 to 0.42) | 1.02 |
| VaultLog.sketch, 10000 logins | 10110.96 | 6404.54 | 6354.30 | 0.63 | 0.63 (0.56 to 0.66) | 0.99 |
| VaultLog.fingerprint, 10000 logins | 3675.52 | 1677.73 | 1620.18 | 0.45 | 0.45 (0.37 to 0.62) | 0.97 |
| VaultLog.deltaPartsFor a new device, 10000 logins | 53035.15 | 34093.85 | 33151.46 | 0.63 | 0.64 (0.55 to 0.67) | 0.97 |
| VaultLog.apply to an empty log, 10000 logins | 346118.95 | 79517.19 | 79431.51 | 0.23 | 0.23 (0.22 to 0.28) | 1.00 |
| one save: UnlockedVault.sealEntry, 10000 logins | 1334.76 | 617.94 | 617.53 | 0.48 | 0.46 (0.44 to 0.53) | 1.00 |
| one save: reconcile with one login changed, 10000 logins | 336726.43 | 157702.93 | 154998.38 | 0.47 | 0.46 (0.44 to 0.54) | 0.98 |
| one save: VaultSlot.open, 10000 logins | 85256.29 | 44779.69 | 44756.97 | 0.52 | 0.53 (0.48 to 0.53) | 1.00 |
| one save: VaultSlot.seal, 10000 logins | 101060.58 | 44672.38 | 44791.41 | 0.45 | 0.44 (0.44 to 0.45) | 1.00 |
| one save: entryIndex of the new list, 10000 logins | 40179.67 | 13744.94 | 13225.01 | 0.34 | 0.35 (0.27 to 0.36) | 0.96 |
| one save, all of it, 10000 logins | 603526.18 | 300594.06 | 301082.77 | 0.50 | 0.50 (0.49 to 0.57) | 1.00 |
| EntryIndex.init, 10000 logins | 61785.65 | 35289.57 | 34968.81 | 0.57 | 0.57 (0.56 to 0.57) | 0.99 |
| EntryIndex.view, by name, 10000 logins | 697.25 | 306.15 | 356.77 | 0.47 | 0.52 (0.48 to 0.60) | 1.17 |
| EntryIndex.view, by date, 10000 logins | 585.99 | 311.36 | 360.24 | 0.56 | 0.61 (0.43 to 0.64) | 1.16 |
| EntryIndex.view, a search, 10000 logins | 188.49 | 70.98 | 88.01 | 0.42 | 0.44 (0.40 to 0.49) | 1.24 |
| EntryIndex.view, "a" typed, 10000 logins | 1350.12 | 414.40 | 414.46 | 0.32 | 0.32 (0.30 to 0.35) | 1.00 |
| EntryIndex.view, "mail" typed, 10000 logins | 882.49 | 340.71 | 351.05 | 0.41 | 0.38 (0.37 to 0.40) | 1.03 |
| EntryIndex.view, "amber" typed, 10000 logins | 503.05 | 97.39 | 165.34 | 0.20 | 0.31 (0.27 to 0.38) | 1.70 |
| lock: the end of an EntryIndex, 10000 logins | 3993.16 | 264.70 | 264.56 | 0.07 | 0.07 (0.06 to 0.07) | 1.00 |
| open one letter: a view and siteLabels of its 634 rows, 10000 logins | 928.70 | 562.98 | 616.95 | 0.62 | 0.66 (0.58 to 0.67) | 1.10 |
| QuickStore.rebuildWith, no memo yet, 10000 logins | 649648.07 | 551186.11 | 552494.49 | 0.85 | 0.85 (0.85 to 0.85) | 1.00 |
| QuickStore.rebuildWith, a memo of all, 10000 logins | 646439.83 | 165036.68 | 157877.34 | 0.25 | 0.24 (0.24 to 0.25) | 0.96 |
| QuickStore.get, 10000 logins | 12148.06 | 124.55 | 114.38 | 0.01 | 0.01 (0.01 to 0.01) | 0.92 |
| QuickStore.find, 10000 logins | 12661.39 | 85.46 | 75.05 | 0.01 | 0.01 (0.01 to 0.01) | 0.88 |
| QuickStore.toBytes, 10000 logins | 15807.35 | 9844.85 | 8841.05 | 0.59 | 0.57 (0.55 to 0.58) | 0.90 |
| lock: QuickKeyMemo.clear, 10000 logins | 1041.44 | 103.69 | 90.42 | 0.09 | 0.09 (0.07 to 0.10) | 0.87 |
| a session of two devices, both sides | 4901.47 | 2379.18 | 2535.68 | 0.50 | 0.52 (0.51 to 0.57) | 1.07 |
| SecureSession.seal and open, 900 KB | 1683.58 | 1279.38 | 1321.93 | 0.76 | 0.78 (0.78 to 0.83) | 1.03 |
| an SSH signature by two devices: sign, cosign, finish | 2450.07 | 1459.02 | 1502.21 | 0.62 | 0.60 (0.57 to 0.62) | 1.03 |
| sealEmergencyKey | 147042.16 | 137257.09 | 137851.38 | 0.93 | 0.92 (0.84 to 1.18) | 1.00 |
| emergencyGalleryPicture, 1024 x 1024 | 427862.17 | 363730.11 | 391063.11 | 0.86 | 0.90 (0.89 to 0.92) | 1.08 |
| HiddenPicture.hide, 1024 x 1024 | 14069229.03 | 15751980.54 | 15225535.21 | 1.12 | 1.09 (0.97 to 1.12) | 0.97 |
| EmergencyKey.fromPicture | 752209.33 | 773410.14 | 776052.51 | 1.07 | 1.05 (1.02 to 1.08) | 1.00 |
