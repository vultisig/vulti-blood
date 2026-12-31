# Every row: main, the branch vulti-wip/picture-speed, and the branch by a compiler with the 128-bit clearing

Linux x86-64, own back end, nothing else running; 31 December 2026. Main is 0cd6dad7 (speed-main-pin.md). The branch is 759b5c6c (pictures and core-speed) by the pin
565f42c7b, 5 runs (both-0 is of an hour before, the same file); and by `vulti/scrub-vl` a0b4943b, one commit on the pin, 4 runs in turns with it. Runs: speed-runs-branch/.
Main's runs were taken eleven hours earlier: compare the ratios to the Rust, which each run takes for itself, not the microseconds. Medians; a ratio is the median of the runs' own.

| Call | Rust µs | Blood µs | main / Rust | branch / Rust (runs) | with the 128-bit clearing (runs) |
|---|--:|--:|--:|--:|--:|
| totpCode | 0.50 | 0.39 | 0.88 | 0.78 (0.78 to 0.80) | 0.80 (0.79 to 0.81) |
| parseOtpauth | 0.60 | 0.55 | 1.12 | 0.93 (0.90 to 0.93) | 0.90 (0.89 to 0.91) |
| generatePassword | 1.42 | 0.55 | 0.39 | 0.39 (0.39 to 0.40) | 0.38 (0.37 to 0.38) |
| passwordHealth, 1,000 logins | 41765.61 | 21399.23 | 0.51 | 0.51 (0.51 to 0.52) | 0.52 (0.51 to 0.52) |
| loginsCsv, 1,000 logins | 2085.25 | 1901.46 | 0.94 | 0.92 (0.90 to 0.93) | 0.94 (0.91 to 0.96) |
| newLogin | 0.91 | 1.18 | 1.72 | 1.30 (1.28 to 1.33) | 1.31 (1.30 to 1.32) |
| totpFromSecret | 0.19 | 0.22 | 1.22 | 1.16 (1.10 to 1.16) | 1.11 (1.05 to 1.11) |
| normalizeVaultName | 0.09 | 0.08 | 0.89 | 0.89 (0.89 to 0.89) | 0.89 (0.78 to 0.89) |
| siteLabels | 0.27 | 0.27 | 1.04 | 0.96 (0.96 to 1.00) | 1.00 (0.96 to 1.00) |
| sealFile, 1 MB | 2197.18 | 1439.99 | 0.69 | 0.67 (0.59 to 0.70) | 0.73 (0.72 to 0.75) |
| openFile, 1 MB | 2316.70 | 1784.97 | 0.80 | 0.77 (0.75 to 0.87) | 0.74 (0.72 to 0.77) |
| planPasswordImport, 1,000 rows | 3328.80 | 3238.61 | 1.00 | 0.99 (0.96 to 1.05) | 1.06 (1.01 to 1.12) |
| a device's part of a setup: new, dealing, 3 shares | 2618.65 | 413.43 | 0.16 | 0.16 (0.15 to 0.16) | 0.17 (0.17 to 0.17) |
| SetupSession.finalize | 26942.58 | 2216.67 | 0.08 | 0.08 (0.08 to 0.09) | 0.08 (0.08 to 0.08) |
| createVaultUnlocked | 1537.21 | 640.86 | 0.43 | 0.42 (0.40 to 0.43) | 0.42 (0.41 to 0.42) |
| KeyShare.fromBytes | 169.18 | 169.56 | 1.01 | 1.00 (0.96 to 1.03) | 1.01 (0.99 to 1.04) |
| Vault.fromBytes | 3.43 | 1.73 | 0.50 | 0.51 (0.49 to 0.52) | 0.51 (0.50 to 0.52) |
| KeyShare.partialUnlock | 2349.44 | 723.97 | 0.31 | 0.31 (0.30 to 0.31) | 0.30 (0.30 to 0.30) |
| Vault.unlock | 8801.17 | 3156.81 | 0.36 | 0.36 (0.36 to 0.37) | 0.36 (0.36 to 0.36) |
| Vault.sealEntry | 1104.13 | 461.16 | 0.42 | 0.42 (0.41 to 0.43) | 0.42 (0.41 to 0.43) |
| Vault.unlock and the first reconcile, 1000 logins | 1066036.42 | 107612.31 | 0.10 | 0.10 (0.10 to 0.13) | 0.11 (0.09 to 0.13) |
| reconcile again, nothing new, 1000 logins | 27273.89 | 8713.17 | 0.31 | 0.31 (0.31 to 0.32) | 0.31 (0.30 to 0.33) |
| lock: the end of a session that has read 1000 logins | 815.29 | 459.50 | 0.59 | 0.61 (0.56 to 0.66) | 0.55 (0.49 to 0.63) |
| VaultLog.fromBytes, 1000 logins | 1795.77 | 1245.81 | 0.72 | 0.69 (0.67 to 0.69) | 0.68 (0.67 to 0.69) |
| VaultLog.toBytes, 1000 logins | 2570.55 | 883.53 | 0.34 | 0.34 (0.31 to 0.35) | 0.34 (0.31 to 0.35) |
| VaultLog.summary, 1000 logins | 250.78 | 99.81 | 0.40 | 0.40 (0.37 to 0.47) | 0.38 (0.38 to 0.39) |
| VaultLog.sketch, 1000 logins | 499.15 | 440.15 | 0.88 | 0.88 (0.84 to 0.89) | 0.85 (0.84 to 0.86) |
| VaultLog.fingerprint, 1000 logins | 130.60 | 114.19 | 0.88 | 0.87 (0.84 to 0.88) | 0.84 (0.84 to 0.85) |
| VaultLog.deltaPartsFor a new device, 1000 logins | 3957.43 | 1570.54 | 0.39 | 0.40 (0.36 to 0.41) | 0.35 (0.34 to 0.36) |
| VaultLog.apply to an empty log, 1000 logins | 34343.68 | 6560.71 | 0.19 | 0.19 (0.18 to 0.20) | 0.19 (0.18 to 0.20) |
| one save: UnlockedVault.sealEntry, 1000 logins | 1166.28 | 485.81 | 0.41 | 0.42 (0.41 to 0.43) | 0.42 (0.42 to 0.43) |
| one save: reconcile with one login changed, 1000 logins | 36214.12 | 13615.34 | 0.36 | 0.37 (0.35 to 0.38) | 0.36 (0.34 to 0.37) |
| one save: VaultSlot.open, 1000 logins | 5598.45 | 3686.88 | 0.65 | 0.63 (0.62 to 0.68) | 0.66 (0.63 to 0.67) |
| one save: VaultSlot.seal, 1000 logins | 6166.86 | 3446.06 | 0.56 | 0.56 (0.55 to 0.57) | 0.58 (0.56 to 0.59) |
| one save: entryIndex of the new list, 1000 logins | 2267.78 | 1462.01 | 0.65 | 0.64 (0.62 to 0.68) | 0.55 (0.54 to 0.56) |
| one save, all of it, 1000 logins | 66691.74 | 30644.12 | 0.44 | 0.46 (0.44 to 0.53) | 0.45 (0.43 to 0.50) |
| EntryIndex.init, 1000 logins | 3915.34 | 2535.03 | 0.65 | 0.65 (0.56 to 0.68) | 0.66 (0.57 to 0.69) |
| EntryIndex.view, by name, 1000 logins | 39.31 | 22.67 | 0.67 | 0.59 (0.53 to 0.61) | 0.56 (0.55 to 0.60) |
| EntryIndex.view, by date, 1000 logins | 34.14 | 26.07 | 0.87 | 0.77 (0.73 to 0.81) | 0.75 (0.71 to 0.79) |
| EntryIndex.view, a search, 1000 logins | 12.37 | 7.70 | 0.77 | 0.62 (0.61 to 0.68) | 0.62 (0.57 to 0.67) |
| EntryIndex.view, "a" typed, 1000 logins | 79.67 | 27.00 | 0.39 | 0.34 (0.34 to 0.36) | 0.34 (0.33 to 0.36) |
| EntryIndex.view, "mail" typed, 1000 logins | 51.63 | 21.88 | 0.48 | 0.42 (0.41 to 0.45) | 0.43 (0.42 to 0.44) |
| EntryIndex.view, "amber" typed, 1000 logins | 23.59 | 9.69 | 0.46 | 0.41 (0.32 to 0.44) | 0.41 (0.40 to 0.43) |
| lock: the end of an EntryIndex, 1000 logins | 228.77 | 31.42 | 0.14 | 0.14 (0.11 to 0.15) | 0.14 (0.11 to 0.15) |
| open one letter: a view and siteLabels of its 51 rows, 1000 logins | 54.21 | 34.40 | 0.72 | 0.63 (0.59 to 0.66) | 0.61 (0.60 to 0.66) |
| QuickStore.rebuildWith, no memo yet, 1000 logins | 63360.80 | 50973.21 | 0.81 | 0.81 (0.80 to 0.85) | 0.81 (0.80 to 0.83) |
| QuickStore.rebuildWith, a memo of all, 1000 logins | 62832.05 | 12139.26 | 0.20 | 0.19 (0.19 to 0.23) | 0.20 (0.19 to 0.22) |
| QuickStore.get, 1000 logins | 495.73 | 45.20 | 0.10 | 0.09 (0.09 to 0.10) | 0.10 (0.09 to 0.10) |
| QuickStore.find, 1000 logins | 495.90 | 44.46 | 0.09 | 0.09 (0.09 to 0.10) | 0.09 (0.08 to 0.09) |
| QuickStore.toBytes, 1000 logins | 1060.43 | 515.29 | 0.49 | 0.49 (0.43 to 0.62) | 0.49 (0.44 to 0.58) |
| lock: QuickKeyMemo.clear, 1000 logins | 96.61 | 7.46 | 0.08 | 0.08 (0.07 to 0.13) | 0.08 (0.06 to 0.10) |
| Vault.unlock and the first reconcile, 10000 logins | 10741944.90 | 1115469.03 | 0.10 | 0.10 (0.10 to 0.12) | 0.10 (0.10 to 0.14) |
| reconcile again, nothing new, 10000 logins | 340650.53 | 159201.08 | 0.44 | 0.47 (0.45 to 0.51) | 0.45 (0.44 to 0.46) |
| lock: the end of a session that has read 10000 logins | 14045.19 | 6455.24 | 0.49 | 0.46 (0.42 to 0.47) | 0.43 (0.42 to 0.49) |
| VaultLog.fromBytes, 10000 logins | 24606.11 | 20966.82 | 0.83 | 0.85 (0.85 to 0.87) | 0.85 (0.83 to 0.87) |
| VaultLog.toBytes, 10000 logins | 40411.11 | 20013.20 | 0.50 | 0.50 (0.48 to 0.53) | 0.49 (0.47 to 0.52) |
| VaultLog.summary, 10000 logins | 6380.38 | 2381.93 | 0.39 | 0.37 (0.34 to 0.38) | 0.37 (0.34 to 0.40) |
| VaultLog.sketch, 10000 logins | 10455.38 | 6538.89 | 0.63 | 0.62 (0.61 to 0.63) | 0.64 (0.62 to 0.64) |
| VaultLog.fingerprint, 10000 logins | 4026.82 | 1698.94 | 0.45 | 0.42 (0.41 to 0.43) | 0.44 (0.43 to 0.48) |
| VaultLog.deltaPartsFor a new device, 10000 logins | 54359.96 | 34011.09 | 0.64 | 0.64 (0.62 to 0.67) | 0.65 (0.60 to 0.67) |
| VaultLog.apply to an empty log, 10000 logins | 353794.95 | 83462.76 | 0.23 | 0.23 (0.22 to 0.24) | 0.24 (0.22 to 0.25) |
| one save: UnlockedVault.sealEntry, 10000 logins | 1438.42 | 703.41 | 0.46 | 0.49 (0.47 to 0.51) | 0.48 (0.46 to 0.52) |
| one save: reconcile with one login changed, 10000 logins | 349300.83 | 162136.00 | 0.46 | 0.47 (0.45 to 0.49) | 0.47 (0.45 to 0.48) |
| one save: VaultSlot.open, 10000 logins | 90014.28 | 46742.01 | 0.53 | 0.52 (0.52 to 0.53) | 0.53 (0.45 to 0.53) |
| one save: VaultSlot.seal, 10000 logins | 104780.32 | 46620.77 | 0.44 | 0.44 (0.44 to 0.45) | 0.44 (0.37 to 0.46) |
| one save: entryIndex of the new list, 10000 logins | 41805.42 | 13598.85 | 0.35 | 0.33 (0.30 to 0.35) | 0.33 (0.29 to 0.37) |
| one save, all of it, 10000 logins | 623465.23 | 313298.49 | 0.50 | 0.50 (0.49 to 0.52) | 0.50 (0.49 to 0.54) |
| EntryIndex.init, 10000 logins | 63551.76 | 35414.27 | 0.57 | 0.56 (0.55 to 0.57) | 0.55 (0.52 to 0.57) |
| EntryIndex.view, by name, 10000 logins | 757.18 | 358.09 | 0.52 | 0.47 (0.46 to 0.54) | 0.49 (0.45 to 0.51) |
| EntryIndex.view, by date, 10000 logins | 636.18 | 366.51 | 0.61 | 0.58 (0.54 to 0.60) | 0.59 (0.48 to 0.62) |
| EntryIndex.view, a search, 10000 logins | 197.50 | 78.19 | 0.44 | 0.42 (0.37 to 0.44) | 0.41 (0.39 to 0.42) |
| EntryIndex.view, "a" typed, 10000 logins | 1394.97 | 409.56 | 0.32 | 0.30 (0.29 to 0.32) | 0.32 (0.31 to 0.32) |
| EntryIndex.view, "mail" typed, 10000 logins | 1047.73 | 348.17 | 0.38 | 0.36 (0.33 to 0.38) | 0.40 (0.39 to 0.40) |
| EntryIndex.view, "amber" typed, 10000 logins | 530.80 | 159.01 | 0.31 | 0.30 (0.22 to 0.35) | 0.21 (0.21 to 0.24) |
| lock: the end of an EntryIndex, 10000 logins | 4352.28 | 291.35 | 0.07 | 0.07 (0.07 to 0.07) | 0.07 (0.07 to 0.07) |
| open one letter: a view and siteLabels of its 634 rows, 10000 logins | 1111.23 | 700.95 | 0.66 | 0.61 (0.58 to 0.64) | 0.60 (0.53 to 0.64) |
| QuickStore.rebuildWith, no memo yet, 10000 logins | 669359.70 | 571030.38 | 0.85 | 0.85 (0.84 to 0.95) | 0.87 (0.86 to 0.88) |
| QuickStore.rebuildWith, a memo of all, 10000 logins | 674342.17 | 178164.24 | 0.24 | 0.26 (0.24 to 0.33) | 0.27 (0.25 to 0.29) |
| QuickStore.get, 10000 logins | 13799.87 | 115.05 | 0.01 | 0.01 (0.00 to 0.01) | 0.01 (0.01 to 0.01) |
| QuickStore.find, 10000 logins | 14331.32 | 85.78 | 0.01 | 0.01 (0.01 to 0.01) | 0.01 (0.01 to 0.01) |
| QuickStore.toBytes, 10000 logins | 17483.14 | 9726.04 | 0.57 | 0.59 (0.55 to 0.64) | 0.57 (0.55 to 0.64) |
| lock: QuickKeyMemo.clear, 10000 logins | 1176.54 | 101.99 | 0.09 | 0.08 (0.04 to 0.09) | 0.09 (0.07 to 0.11) |
| a session of two devices, both sides | 4992.44 | 2639.83 | 0.52 | 0.52 (0.52 to 0.58) | 0.51 (0.49 to 0.52) |
| SecureSession.seal and open, 900 KB | 1707.47 | 1349.64 | 0.78 | 0.79 (0.77 to 0.91) | 0.77 (0.74 to 0.79) |
| an SSH signature by two devices: sign, cosign, finish | 2545.27 | 1514.51 | 0.60 | 0.60 (0.53 to 0.61) | 0.62 (0.62 to 0.63) |
| sealEmergencyKey | 147882.93 | 139437.56 | 0.92 | 0.94 (0.93 to 0.95) | 0.93 (0.91 to 1.10) |
| emergencyGalleryPicture, 1024 x 1024 | 458845.78 | 434348.39 | 0.90 | 0.95 (0.89 to 1.05) | 0.90 (0.83 to 0.92) |
| HiddenPicture.hide, 1024 x 1024 | 14936727.67 | 10219491.09 | 1.09 | 0.70 (0.66 to 0.71) | 0.69 (0.67 to 0.73) |
| EmergencyKey.fromPicture | 820446.83 | 704128.93 | 1.05 | 0.85 (0.84 to 0.87) | 0.83 (0.78 to 0.91) |
