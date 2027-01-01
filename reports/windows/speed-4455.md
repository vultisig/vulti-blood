# The core's speed on a real Windows, beside the Rust: builds 4455 and 4450

1 January 2027, step `speed` of `checks/windows/runner.sh` on GitHub's machines. 4455: [run 53114239392](https://github.com/vultisig/vulti-blood/actions/runs/53114239392), Intel(R) Xeon(R) 6973P-C (x64) and Cobalt 100 (ARM). 4450: run 53091129501.
Each call by this app's core and by the released app's Rust, on the same machine; the median of its rounds, in µs. x64 is x86-64-v2, as the app ships. The last column of each pair is Blood / Rust: below 1 is faster; 4450's beside it.
`speed.md` is the older table, of December.

89 calls. In the middle 0.52 (x64) and 0.48 (ARM). Slower than the Rust in 4455, 4450's in brackets:

- x64: EntryIndex.view, "mail" typed, 1000 logins 1.12 (1.35).
- ARM: planPasswordImport, 1,000 rows 1.09 (0.92); VaultLog.fromBytes, 1000 logins 1.34 (1.36); emergencyGalleryPicture, 1024 x 1024 1.08 (1.09).

Slower in both runs: EntryIndex.view, "mail" typed, 1000 logins on x64; VaultLog.fromBytes, 1000 logins; emergencyGalleryPicture, 1024 x 1024 on ARM. Nobody has looked for the cause.

- A runner is a shared virtual machine: a row within some 10 % of 1 says nothing.
- What UniFFI adds on both sides in the released app is not in the Rust's time, so the comparison favours the Rust.
- The core alone, not the app beside the released app.

| Call | x64 Rust | x64 Blood | ratio | 4450 | ARM Rust | ARM Blood | ratio | 4450 |
|---|--:|--:|--:|--:|--:|--:|--:|--:|
| totpCode | 0.47 | 0.26 | 0.55 | 0.57 | 0.73 | 0.48 | 0.66 | 0.67 |
| parseOtpauth | 0.97 | 0.35 | 0.36 | 0.46 | 0.68 | 0.41 | 0.60 | 0.59 |
| generatePassword | 0.22 | 0.17 | 0.77 | 0.88 | 0.25 | 0.23 | 0.90 | 0.89 |
| passwordHealth, 1,000 logins | 30032.40 | 15174.70 | 0.51 | 0.56 | 27997.00 | 22052.70 | 0.79 | 0.79 |
| loginsCsv, 1,000 logins | 2256.30 | 1350.25 | 0.60 | 0.68 | 1395.08 | 1260.20 | 0.90 | 0.91 |
| newLogin | 0.58 | 0.47 | 0.81 | 0.94 | 0.65 | 0.54 | 0.83 | 0.83 |
| totpFromSecret | 0.27 | 0.12 | 0.44 | 0.50 | 0.27 | 0.16 | 0.61 | 0.61 |
| normalizeVaultName | 0.14 | 0.06 | 0.38 | 0.39 | 0.16 | 0.08 | 0.49 | 0.47 |
| siteLabels | 0.32 | 0.17 | 0.52 | 0.59 | 0.34 | 0.26 | 0.76 | 0.76 |
| sealFile, 1 MB | 2770.50 | 1342.10 | 0.48 | 0.62 | 5434.80 | 1689.10 | 0.31 | 0.31 |
| openFile, 1 MB | 2353.30 | 1282.50 | 0.54 | 0.70 | 4932.90 | 1694.10 | 0.34 | 0.35 |
| planPasswordImport, 1,000 rows | 2997.00 | 2759.00 | 0.92 | 0.95 | 2545.10 | 2786.60 | 1.09 | 0.92 |
| a device's part of a setup: new, dealing, 3 shares | 1490.15 | 271.85 | 0.18 | 0.14 | 2577.50 | 377.35 | 0.15 | 0.15 |
| SetupSession.finalize | 15780.20 | 1503.40 | 0.10 | 0.08 | 27108.50 | 2114.50 | 0.08 | 0.08 |
| createVaultUnlocked | 979.15 | 535.65 | 0.55 | 0.42 | 1523.35 | 682.75 | 0.45 | 0.45 |
| KeyShare.fromBytes | 151.72 | 122.81 | 0.81 | 1.03 | 203.43 | 155.59 | 0.76 | 0.77 |
| Vault.fromBytes | 2.25 | 1.62 | 0.72 | 0.67 | 3.00 | 2.48 | 0.83 | 0.82 |
| KeyShare.partialUnlock | 1437.70 | 557.93 | 0.39 | 0.29 | 2316.30 | 703.30 | 0.30 | 0.30 |
| Vault.unlock | 5400.80 | 2478.00 | 0.46 | 0.35 | 8609.30 | 3154.90 | 0.37 | 0.37 |
| Vault.sealEntry | 694.01 | 361.83 | 0.52 | 0.40 | 1057.33 | 444.05 | 0.42 | 0.42 |
| Vault.unlock and the first reconcile, 1000 logins | 685290.40 | 123799.30 | 0.18 | 0.14 | 1088687.80 | 102774.00 | 0.09 | 0.09 |
| reconcile again, nothing new, 1000 logins | 20462.20 | 6973.80 | 0.34 | 0.33 | 19803.30 | 6545.80 | 0.33 | 0.33 |
| lock: the end of a session that has read 1000 logins | 783.50 | 333.20 | 0.43 | 0.48 | 387.00 | 275.10 | 0.71 | 0.67 |
| VaultLog.fromBytes, 1000 logins | 2898.65 | 1298.30 | 0.45 | 0.41 | 952.10 | 1272.42 | 1.34 | 1.36 |
| VaultLog.toBytes, 1000 logins | 3774.40 | 639.70 | 0.17 | 0.20 | 3163.50 | 1080.50 | 0.34 | 0.35 |
| VaultLog.summary, 1000 logins | 200.14 | 80.17 | 0.40 | 0.44 | 172.34 | 108.39 | 0.63 | 0.61 |
| VaultLog.sketch, 1000 logins | 363.76 | 329.26 | 0.91 | 0.90 | 1036.45 | 323.07 | 0.31 | 0.31 |
| VaultLog.fingerprint, 1000 logins | 93.93 | 82.27 | 0.88 | 0.93 | 325.17 | 89.62 | 0.28 | 0.27 |
| VaultLog.deltaPartsFor a new device, 1000 logins | 5051.30 | 1054.10 | 0.21 | 0.25 | 2192.50 | 1332.30 | 0.61 | 0.61 |
| VaultLog.apply to an empty log, 1000 logins | 23105.60 | 4330.60 | 0.19 | 0.19 | 28243.80 | 4788.00 | 0.17 | 0.17 |
| one save: UnlockedVault.sealEntry, 1000 logins | 655.00 | 342.50 | 0.52 | 0.39 | 1097.60 | 465.30 | 0.42 | 0.42 |
| one save: reconcile with one login changed, 1000 logins | 24549.40 | 10078.10 | 0.41 | 0.39 | 28985.60 | 10908.30 | 0.38 | 0.38 |
| one save: VaultSlot.open, 1000 logins | 8519.40 | 5058.50 | 0.59 | 0.53 | 10944.40 | 4397.90 | 0.40 | 0.40 |
| one save: VaultSlot.seal, 1000 logins | 9171.20 | 6011.40 | 0.66 | 0.54 | 12713.40 | 5247.10 | 0.41 | 0.41 |
| one save: entryIndex of the new list, 1000 logins | 1497.90 | 969.20 | 0.65 | 0.62 | 1495.20 | 991.50 | 0.66 | 0.66 |
| one save, all of it, 1000 logins | 62022.00 | 30880.20 | 0.50 | 0.43 | 68994.10 | 29563.40 | 0.43 | 0.45 |
| EntryIndex.init, 1000 logins | 2170.25 | 1982.85 | 0.91 | 0.81 | 2218.65 | 1791.00 | 0.81 | 0.79 |
| EntryIndex.view, by name, 1000 logins | 27.62 | 19.25 | 0.70 | 0.64 | 40.65 | 20.66 | 0.51 | 0.50 |
| EntryIndex.view, by date, 1000 logins | 24.16 | 23.71 | 0.98 | 0.91 | 33.63 | 23.82 | 0.71 | 0.70 |
| EntryIndex.view, a search, 1000 logins | 9.53 | 7.89 | 0.83 | 0.69 | 13.15 | 6.81 | 0.52 | 0.51 |
| EntryIndex.view, "a" typed, 1000 logins | 52.40 | 21.80 | 0.42 | 0.45 | 67.50 | 24.00 | 0.36 | 0.36 |
| EntryIndex.view, "mail" typed, 1000 logins | 34.90 | 39.20 | 1.12 | 1.35 | 47.10 | 24.80 | 0.53 | 0.52 |
| EntryIndex.view, "amber" typed, 1000 logins | 20.20 | 15.40 | 0.76 | 0.82 | 22.90 | 10.30 | 0.45 | 0.45 |
| lock: the end of an EntryIndex, 1000 logins | 136.30 | 20.60 | 0.15 | 0.09 | 140.30 | 15.80 | 0.11 | 0.11 |
| open one letter: a view and siteLabels of its 51 rows, 1000 logins | 44.01 | 27.69 | 0.63 | 0.58 | 56.55 | 30.41 | 0.54 | 0.54 |
| QuickStore.rebuildWith, no memo yet, 1000 logins | 37830.20 | 34607.40 | 0.91 | 0.75 | 58529.60 | 39835.70 | 0.68 | 0.67 |
| QuickStore.rebuildWith, a memo of all, 1000 logins | 36308.30 | 7555.10 | 0.21 | 0.15 | 58235.30 | 9443.10 | 0.16 | 0.17 |
| QuickStore.get, 1000 logins | 351.75 | 30.31 | 0.09 | 0.11 | 323.43 | 32.33 | 0.10 | 0.10 |
| QuickStore.find, 1000 logins | 352.95 | 27.89 | 0.08 | 0.11 | 299.14 | 28.59 | 0.10 | 0.09 |
| QuickStore.toBytes, 1000 logins | 1032.47 | 831.32 | 0.81 | 0.44 | 724.08 | 371.21 | 0.51 | 0.50 |
| lock: QuickKeyMemo.clear, 1000 logins | 25.00 | 4.50 | 0.18 | 0.11 | 23.10 | 3.90 | 0.17 | 0.18 |
| Vault.unlock and the first reconcile, 10000 logins | 6791834.70 | 1218445.50 | 0.18 | 0.14 | 10852124.20 | 1034702.90 | 0.10 | 0.10 |
| reconcile again, nothing new, 10000 logins | 233216.90 | 95445.40 | 0.41 | 0.45 | 232770.70 | 111303.20 | 0.48 | 0.47 |
| lock: the end of a session that has read 10000 logins | 6959.60 | 4403.90 | 0.63 | 0.87 | 5338.50 | 4070.60 | 0.76 | 0.76 |
| VaultLog.fromBytes, 10000 logins | 23868.60 | 11007.40 | 0.46 | 0.50 | 15451.90 | 14385.60 | 0.93 | 0.93 |
| VaultLog.toBytes, 10000 logins | 37621.80 | 17647.10 | 0.47 | 0.44 | 27981.80 | 17547.70 | 0.63 | 0.63 |
| VaultLog.summary, 10000 logins | 3231.20 | 1478.70 | 0.46 | 0.54 | 1978.80 | 1292.75 | 0.65 | 0.66 |
| VaultLog.sketch, 10000 logins | 4437.30 | 3990.60 | 0.90 | 0.96 | 10882.30 | 3914.60 | 0.36 | 0.39 |
| VaultLog.fingerprint, 10000 logins | 1460.20 | 950.42 | 0.65 | 0.90 | 3575.90 | 1188.40 | 0.33 | 0.33 |
| VaultLog.deltaPartsFor a new device, 10000 logins | 37856.70 | 22956.60 | 0.61 | 0.51 | 32867.00 | 21372.80 | 0.65 | 0.65 |
| VaultLog.apply to an empty log, 10000 logins | 256595.50 | 64750.50 | 0.25 | 0.26 | 287325.80 | 51048.20 | 0.18 | 0.18 |
| one save: UnlockedVault.sealEntry, 10000 logins | 830.50 | 501.80 | 0.60 | 0.41 | 1235.70 | 566.80 | 0.46 | 0.46 |
| one save: reconcile with one login changed, 10000 logins | 247413.70 | 114190.40 | 0.46 | 0.47 | 233494.60 | 114716.80 | 0.49 | 0.50 |
| one save: VaultSlot.open, 10000 logins | 87432.80 | 61827.00 | 0.71 | 0.60 | 126995.70 | 54851.70 | 0.43 | 0.44 |
| one save: VaultSlot.seal, 10000 logins | 97805.70 | 64109.20 | 0.66 | 0.50 | 132205.10 | 54788.00 | 0.41 | 0.42 |
| one save: entryIndex of the new list, 10000 logins | 17200.90 | 11910.50 | 0.69 | 0.61 | 16937.50 | 10192.70 | 0.60 | 0.60 |
| one save, all of it, 10000 logins | 532789.90 | 289912.50 | 0.54 | 0.51 | 569051.70 | 274042.70 | 0.48 | 0.48 |
| EntryIndex.init, 10000 logins | 30145.10 | 25091.10 | 0.83 | 0.71 | 27023.90 | 24373.20 | 0.90 | 0.90 |
| EntryIndex.view, by name, 10000 logins | 432.81 | 221.66 | 0.51 | 0.68 | 557.29 | 298.65 | 0.54 | 0.53 |
| EntryIndex.view, by date, 10000 logins | 459.00 | 245.64 | 0.54 | 0.75 | 643.89 | 333.93 | 0.52 | 0.55 |
| EntryIndex.view, a search, 10000 logins | 171.98 | 58.13 | 0.34 | 0.54 | 192.29 | 65.42 | 0.34 | 0.34 |
| EntryIndex.view, "a" typed, 10000 logins | 1066.30 | 337.60 | 0.32 | 0.32 | 1035.90 | 336.10 | 0.32 | 0.32 |
| EntryIndex.view, "mail" typed, 10000 logins | 708.40 | 517.50 | 0.73 | 0.92 | 691.00 | 303.80 | 0.44 | 0.44 |
| EntryIndex.view, "amber" typed, 10000 logins | 445.00 | 158.70 | 0.36 | 0.43 | 401.00 | 90.90 | 0.23 | 0.23 |
| lock: the end of an EntryIndex, 10000 logins | 1606.10 | 587.20 | 0.37 | 0.23 | 1429.30 | 77.20 | 0.05 | 0.05 |
| open one letter: a view and siteLabels of its 634 rows, 10000 logins | 643.86 | 382.61 | 0.59 | 0.63 | 800.72 | 479.47 | 0.60 | 0.59 |
| QuickStore.rebuildWith, no memo yet, 10000 logins | 401247.60 | 387286.60 | 0.97 | 0.79 | 602539.00 | 422451.20 | 0.70 | 0.70 |
| QuickStore.rebuildWith, a memo of all, 10000 logins | 401109.20 | 110152.90 | 0.27 | 0.21 | 600242.50 | 115900.30 | 0.19 | 0.20 |
| QuickStore.get, 10000 logins | 4027.10 | 46.10 | 0.01 | 0.01 | 3502.00 | 48.00 | 0.01 | 0.01 |
| QuickStore.find, 10000 logins | 3907.60 | 40.70 | 0.01 | 0.01 | 4623.90 | 55.50 | 0.01 | 0.01 |
| QuickStore.toBytes, 10000 logins | 17246.90 | 12034.60 | 0.70 | 0.64 | 15351.60 | 12620.70 | 0.82 | 0.83 |
| lock: QuickKeyMemo.clear, 10000 logins | 480.80 | 52.30 | 0.11 | 0.03 | 266.80 | 19.10 | 0.07 | 0.07 |
| a session of two devices, both sides | 3359.40 | 2278.70 | 0.68 | 0.57 | 5616.50 | 3023.80 | 0.54 | 0.52 |
| SecureSession.seal and open, 900 KB | 1639.95 | 1602.75 | 0.98 | 0.90 | 4221.30 | 1921.20 | 0.46 | 0.46 |
| an SSH signature by two devices: sign, cosign, finish | 2092.10 | 1021.90 | 0.49 | 0.59 | 2821.25 | 1340.30 | 0.48 | 0.47 |
| sealEmergencyKey | 112970.80 | 102917.20 | 0.91 | 1.02 | 336503.70 | 110857.80 | 0.33 | 0.33 |
| emergencyGalleryPicture, 1024 x 1024 | 496243.60 | 424694.40 | 0.86 | 0.66 | 327392.60 | 353688.60 | 1.08 | 1.09 |
| HiddenPicture.hide, 1024 x 1024 | 10368581.50 | 9258483.30 | 0.89 | 0.81 | 7628521.90 | 5611590.00 | 0.74 | 0.74 |
| EmergencyKey.fromPicture | 646382.00 | 596436.40 | 0.92 | 0.85 | 418924.40 | 353716.00 | 0.84 | 0.84 |
