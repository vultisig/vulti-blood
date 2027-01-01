# Speed on Windows, beside the Rust

Build 4450, 1 January 2027, [run 53091129501](https://github.com/vultisig/vulti-blood/actions/runs/53091129501), step `speed` of `checks/windows/runner.sh`: each call by the core of this app and by the released app's Rust, one after the other on one
machine of GitHub's. x64: AMD EPYC 9V74; ARM: Cobalt 100. µs. The last column of each is Blood / Rust: below 1 is faster. What ships is the first column pair (any x86-64-v2 PC); AVX2 is the same core for newer PCs, which does not ship.
One run on a shared machine: a few per cent are noise, and so may a single odd line be.

30 calls. Slower than the Rust: on x64 KeyShare.fromBytes 1.03; on ARM VaultLog.fromBytes, 1000 logins 1.36. In the middle 0.48 and 0.59.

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
