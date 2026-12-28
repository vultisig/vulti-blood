# The core's speed on a real Windows, beside the Rust

**Since 2026-12-28 the app is built for x86-64-v2; its numbers, those of v3 beside it and of arm64 are at the top of `plan.md` (run 52204769884).** The table below is of x86-64-v3.

2026-12-27, run 52166626770 of `.github/workflows/windows.yml`, GitHub's `windows-2025`, x64. `mac/differential/examples/speed.rs`: the released app's crates built there by MSVC, and the Blood library that is built on Linux. The median of 21 rounds, or of 5 where one is slow; in microseconds.

**89 rows. Blood is faster in 83, the same in 1, slower in 5. The middle row takes 0.48 of the Rust's time.**

Slower: newLogin 1.81; EntryIndex.init, 1000 logins 1.02; EntryIndex.view, by date, 1000 logins 1.12; VaultLog.sketch, 10000 logins 1.02; HiddenPicture.hide, 1024 x 1024 1.08.

- **A runner is a shared virtual machine**: one run, not a quiet PC. A row within some 10% of 1 says nothing.
- What UniFFI adds on both sides in the released app is not in the Rust's time, so the comparison favours the Rust.
- This is the core alone. The app beside the released app (start, first page, open, search, scroll: decision 40) needs a PC: `needs-windows.md`, entry 5.

| Call | Rust µs | Blood µs | Blood / Rust |
|---|--:|--:|--:|
| totpCode | 0.61 | 0.37 | 0.60 |
| parseOtpauth | 0.99 | 0.62 | 0.63 |
| generatePassword | 0.28 | 0.27 | 0.97 |
| passwordHealth, 1,000 logins | 41083.80 | 21983.50 | 0.54 |
| loginsCsv, 1,000 logins | 2526.10 | 1881.95 | 0.75 |
| newLogin | 0.79 | 1.43 | 1.81 |
| totpFromSecret | 0.37 | 0.21 | 0.57 |
| normalizeVaultName | 0.20 | 0.08 | 0.39 |
| siteLabels | 0.44 | 0.25 | 0.57 |
| sealFile, 1 MB | 2360.40 | 1043.00 | 0.44 |
| openFile, 1 MB | 2109.05 | 1044.55 | 0.50 |
| planPasswordImport, 1,000 rows | 3640.20 | 3630.20 | 1.00 |
| a device's part of a setup: new, dealing, 3 shares | 2917.15 | 411.65 | 0.14 |
| SetupSession.finalize | 30977.80 | 2237.60 | 0.07 |
| createVaultUnlocked | 1700.30 | 659.20 | 0.39 |
| KeyShare.fromBytes | 181.42 | 173.48 | 0.96 |
| Vault.fromBytes | 3.20 | 1.91 | 0.60 |
| KeyShare.partialUnlock | 2701.20 | 737.20 | 0.27 |
| Vault.unlock | 9857.50 | 3233.10 | 0.33 |
| Vault.sealEntry | 1219.18 | 457.27 | 0.38 |
| Vault.unlock and the first reconcile, 1000 logins | 1236417.60 | 165680.80 | 0.13 |
| reconcile again, nothing new, 1000 logins | 24489.00 | 10056.00 | 0.41 |
| lock: the end of a session that has read 1000 logins | 640.00 | 394.10 | 0.62 |
| VaultLog.fromBytes, 1000 logins | 2910.40 | 1127.90 | 0.39 |
| VaultLog.toBytes, 1000 logins | 3832.90 | 560.20 | 0.15 |
| VaultLog.summary, 1000 logins | 263.62 | 114.86 | 0.44 |
| VaultLog.sketch, 1000 logins | 410.44 | 392.65 | 0.96 |
| VaultLog.fingerprint, 1000 logins | 107.61 | 98.63 | 0.92 |
| VaultLog.deltaPartsFor a new device, 1000 logins | 4565.90 | 1459.40 | 0.32 |
| VaultLog.apply to an empty log, 1000 logins | 28214.90 | 5630.80 | 0.20 |
| one save: UnlockedVault.sealEntry, 1000 logins | 1243.90 | 459.70 | 0.37 |
| one save: reconcile with one login changed, 1000 logins | 32324.60 | 13714.00 | 0.42 |
| one save: VaultSlot.open, 1000 logins | 7926.40 | 2559.60 | 0.32 |
| one save: VaultSlot.seal, 1000 logins | 10004.00 | 3372.90 | 0.34 |
| one save: entryIndex of the new list, 1000 logins | 1783.80 | 1600.30 | 0.90 |
| one save, all of it, 1000 logins | 71045.90 | 33875.70 | 0.48 |
| EntryIndex.init, 1000 logins | 2715.15 | 2759.15 | 1.02 |
| EntryIndex.view, by name, 1000 logins | 41.26 | 22.74 | 0.55 |
| EntryIndex.view, by date, 1000 logins | 35.01 | 39.07 | 1.12 |
| EntryIndex.view, a search, 1000 logins | 12.62 | 6.89 | 0.55 |
| EntryIndex.view, "a" typed, 1000 logins | 73.10 | 29.80 | 0.41 |
| EntryIndex.view, "mail" typed, 1000 logins | 45.60 | 20.30 | 0.45 |
| EntryIndex.view, "amber" typed, 1000 logins | 25.40 | 8.80 | 0.35 |
| lock: the end of an EntryIndex, 1000 logins | 155.80 | 14.80 | 0.09 |
| open one letter: a view and siteLabels of its 51 rows, 1000 logins | 63.93 | 33.05 | 0.52 |
| QuickStore.rebuildWith, no memo yet, 1000 logins | 62840.60 | 45811.00 | 0.73 |
| QuickStore.rebuildWith, a memo of all, 1000 logins | 61900.10 | 32953.40 | 0.53 |
| QuickStore.get, 1000 logins | 350.99 | 40.24 | 0.11 |
| QuickStore.find, 1000 logins | 345.14 | 37.46 | 0.11 |
| QuickStore.toBytes, 1000 logins | 1278.10 | 483.28 | 0.38 |
| lock: QuickKeyMemo.clear, 1000 logins | 26.90 | 2.80 | 0.10 |
| Vault.unlock and the first reconcile, 10000 logins | 12266847.60 | 1717616.60 | 0.14 |
| reconcile again, nothing new, 10000 logins | 259062.80 | 157037.20 | 0.61 |
| lock: the end of a session that has read 10000 logins | 6614.50 | 5447.00 | 0.82 |
| VaultLog.fromBytes, 10000 logins | 27423.80 | 11112.40 | 0.41 |
| VaultLog.toBytes, 10000 logins | 41933.10 | 16174.50 | 0.39 |
| VaultLog.summary, 10000 logins | 3503.50 | 1768.90 | 0.50 |
| VaultLog.sketch, 10000 logins | 4308.70 | 4378.70 | 1.02 |
| VaultLog.fingerprint, 10000 logins | 1126.10 | 1016.28 | 0.90 |
| VaultLog.deltaPartsFor a new device, 10000 logins | 47028.30 | 22674.60 | 0.48 |
| VaultLog.apply to an empty log, 10000 logins | 297947.20 | 65177.10 | 0.22 |
| one save: UnlockedVault.sealEntry, 10000 logins | 1325.00 | 513.40 | 0.39 |
| one save: reconcile with one login changed, 10000 logins | 266138.20 | 171129.10 | 0.64 |
| one save: VaultSlot.open, 10000 logins | 83001.80 | 31917.10 | 0.38 |
| one save: VaultSlot.seal, 10000 logins | 116009.40 | 33805.10 | 0.29 |
| one save: entryIndex of the new list, 10000 logins | 20716.50 | 19506.60 | 0.94 |
| one save, all of it, 10000 logins | 577386.60 | 293783.30 | 0.51 |
| EntryIndex.init, 10000 logins | 36969.80 | 35088.20 | 0.95 |
| EntryIndex.view, by name, 10000 logins | 432.94 | 246.32 | 0.57 |
| EntryIndex.view, by date, 10000 logins | 547.26 | 381.16 | 0.70 |
| EntryIndex.view, a search, 10000 logins | 154.67 | 56.31 | 0.36 |
| EntryIndex.view, "a" typed, 10000 logins | 1072.00 | 349.50 | 0.33 |
| EntryIndex.view, "mail" typed, 10000 logins | 688.40 | 258.20 | 0.38 |
| EntryIndex.view, "amber" typed, 10000 logins | 426.00 | 75.50 | 0.18 |
| lock: the end of an EntryIndex, 10000 logins | 1972.00 | 417.20 | 0.21 |
| open one letter: a view and siteLabels of its 634 rows, 10000 logins | 726.26 | 386.59 | 0.53 |
| QuickStore.rebuildWith, no memo yet, 10000 logins | 648705.90 | 502196.70 | 0.77 |
| QuickStore.rebuildWith, a memo of all, 10000 logins | 648956.00 | 370486.80 | 0.57 |
| QuickStore.get, 10000 logins | 6599.20 | 59.80 | 0.01 |
| QuickStore.find, 10000 logins | 7114.20 | 57.30 | 0.01 |
| QuickStore.toBytes, 10000 logins | 20699.80 | 11022.10 | 0.53 |
| lock: QuickKeyMemo.clear, 10000 logins | 651.60 | 41.70 | 0.06 |
| a session of two devices, both sides | 5427.00 | 2496.10 | 0.46 |
| SecureSession.seal and open, 900 KB | 1811.30 | 920.95 | 0.51 |
| an SSH signature by two devices: sign, cosign, finish | 2507.60 | 1471.05 | 0.59 |
| sealEmergencyKey | 136838.70 | 133296.70 | 0.97 |
| emergencyGalleryPicture, 1024 x 1024 | 902933.00 | 502781.50 | 0.56 |
| HiddenPicture.hide, 1024 x 1024 | 11422948.50 | 12384907.20 | 1.08 |
| EmergencyKey.fromPicture | 732733.70 | 722678.00 | 0.99 |
