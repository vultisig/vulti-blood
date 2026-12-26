# Speed: the app's calls, Blood beside the Rust

**Linux x86-64, one shared cloud machine (Xeon, 2.3 GHz), load under 3, 2026-12-26.** The Mac's own times are in `../handoff/mac/`; it repeats this with `mac/differential/speed.sh <folder of build.sh -o>`.

**The library measured is a little older than main:** the short-texts branch at 6bd3b0f5 with this library's own part; the ports' copies were made faster after it. Without `step7/picture-speed.patch`.

**WRONG, being measured again: all `QuickStore` rows.** The made-up logins had `quick` off, so the store they were timed on was nearly empty. With it on, as an app saves a login, the whole rebuild of 10,000 logins took Blood 1.6 to 2 times the Rust's time:
`blood/quick` kept its lists sorted by inserting, which grows with the square of the sites. `step7/quick-rebuild.patch` mends that: 0.33 s against 0.68 s for 10,000 sites, on a busy machine. The other rows do not use the store.

- **69 of 74 rows (the wrong ones counted): Blood is as fast or faster.** Unlock 0.45 of the Rust's time, unlock with a first reconcile 0.54, a lock 0.20 to 0.30, words typed at 10,000 logins 0.18 to 0.44.
- **Slower by over 5%: 4 rows.**

| Row | | Why |
|---|--:|---|
| `HiddenPicture.hide` | 1.18 | the transform and the blur. With the waiting patch 1.05 and 1.06, two runs; the bytes are the same |
| `Vault.fromBytes` | 1.59 | 3.2 µs against 2.0, once a vault is opened: reading 7 KB of JSON, in `blood/shares`, which is frozen |
| `loginsCsv` | 1.08 | since the short secrets are kept in blocks of their own (0.88 before): 0.1 ms for 1,000 logins. Kept: it is what leaves no short password behind |
| `siteLabels` | 1.06 | 0.01 µs; clang 0.99 |

**Changed since the first table:** the list by date sorts by number, without a call back for each pair (2.80 to 0.80); a search looks at what the last one left first (1.44 to 0.62); the locked store works out a site's point once, not twice (rebuild 1.24 to 0.84, get and find 1.13 to 0.67).
The first table also counted the timing program's own work as Blood's, about 0.6 µs a call: that was most of `siteLabels` (4.64).
Found from the Mac's times: Swift's answer buffer began at 64 KB, and a view of 10,000 logins was made twice; it begins at 1 MB.

µs. Each figure is the median of three runs, each the median of 21 rounds (5 for what takes over 50 ms; up to 201 for a lock and for words typed, each on a new object). **Bold: over 1.05.** Rust: from owned arguments to an owned answer, **without** what UniFFI adds in the app.
Blood: from the frame of the arguments to the frame of the answer, without Swift's side. The device's key and a person's time are in neither. Blood 0.0.22. The Rust's column is of all six runs.

| Call | Rust | Blood | Blood / Rust | three runs | Blood, clang | clang / Rust |
|---|--:|--:|--:|---|--:|--:|
| totpCode | 0.38 | 0.27 | 0.70 | 0.69 to 0.7 | 0.28 | 0.72 |
| parseOtpauth | 0.47 | 0.42 | 0.89 | 0.89 to 0.89 | 0.41 | 0.84 |
| generatePassword | 1.10 | 0.37 | 0.34 | 0.33 to 0.34 | 0.37 | 0.34 |
| passwordHealth, 1,000 logins | 30,618 | 14,112 | 0.46 | 0.46 to 0.47 | 14,166 | 0.46 |
| loginsCsv, 1,000 logins | 1,397 | 1,496 | **1.08** | 1.07 to 1.08 | 1,512 | **1.07** |
| siteLabels | 0.17 | 0.18 | **1.06** | 1.05 to 1.06 | 0.17 | 0.99 |
| sealFile, 1 MB | 1,504 | 995 | 0.66 | 0.66 to 0.66 | 993 | 0.66 |
| openFile, 1 MB | 1,438 | 990 | 0.69 | 0.69 to 0.69 | 989 | 0.69 |
| planPasswordImport, 1,000 rows | 2,532 | 2,182 | 0.86 | 0.86 to 0.87 | 2,146 | 0.83 |
| a device's part of a setup: new, dealing, 3 shares | 1,482 | 294 | 0.20 | 0.2 to 0.2 | 294 | 0.20 |
| SetupSession.finalize | 15,366 | 1,541 | 0.10 | 0.1 to 0.1 | 1,535 | 0.10 |
| createVaultUnlocked | 870 | 482 | 0.55 | 0.55 to 0.55 | 483 | 0.56 |
| KeyShare.fromBytes | 138 | 116 | 0.84 | 0.81 to 0.84 | 115 | 0.84 |
| Vault.fromBytes | 2.04 | 3.24 | **1.59** | 1.59 to 1.6 | 3.29 | **1.61** |
| KeyShare.partialUnlock | 1,304 | 518 | 0.40 | 0.4 to 0.4 | 519 | 0.40 |
| Vault.unlock | 5,110 | 2,277 | 0.45 | 0.44 to 0.47 | 2,281 | 0.45 |
| Vault.sealEntry | 602 | 323 | 0.54 | 0.54 to 0.54 | 325 | 0.54 |
| Vault.unlock and the first reconcile, 1000 logins | 620,130 | 335,117 | 0.54 | 0.54 to 0.55 | 339,927 | 0.55 |
| reconcile again, nothing new, 1000 logins | 19,173 | 6,120 | 0.33 | 0.32 to 0.36 | 7,586 | 0.38 |
| lock: the end of a session that has read 1000 logins | 901 | 182 | 0.20 | 0.2 to 0.2 | 240 | 0.26 |
| VaultLog.fromBytes, 1000 logins | 1,041 | 615 | 0.59 | 0.59 to 0.6 | 864 | 0.67 |
| VaultLog.toBytes, 1000 logins | 1,262 | 654 | 0.53 | 0.52 to 0.53 | 878 | 0.61 |
| VaultLog.summary, 1000 logins | 178 | 68.38 | 0.40 | 0.39 to 0.41 | 71.78 | 0.40 |
| VaultLog.sketch, 1000 logins | 370 | 321 | 0.87 | 0.83 to 0.87 | 321 | 0.87 |
| VaultLog.fingerprint, 1000 logins | 89.19 | 78.34 | 0.88 | 0.87 to 0.88 | 78.38 | 0.88 |
| VaultLog.deltaPartsFor a new device, 1000 logins | 1,954 | 1,327 | 0.71 | 0.66 to 0.72 | 1,918 | 0.81 |
| VaultLog.apply to an empty log, 1000 logins | 21,191 | 4,141 | 0.20 | 0.19 to 0.23 | 5,353 | 0.25 |
| EntryIndex.init, 1000 logins | 2,449 | 1,842 | 0.77 | 0.77 to 0.77 | 1,940 | 0.75 |
| EntryIndex.view, by name, 1000 logins | 24.45 | 15.40 | 0.63 | 0.62 to 0.88 | 14.59 | 0.59 |
| EntryIndex.view, by date, 1000 logins | 22.80 | 19.81 | 0.80 | 0.8 to 1.2 | 17.83 | 0.78 |
| EntryIndex.view, a search, 1000 logins | 8.79 | 5.45 | 0.62 | 0.61 to 1.33 | 5.16 | 0.59 |
| EntryIndex.view, "a" typed, 1000 logins | 53.80 | 28.59 | 0.53 | 0.51 to 0.53 | 28.36 | 0.52 |
| EntryIndex.view, "mail" typed, 1000 logins | 38.89 | 18.61 | 0.48 | 0.46 to 0.48 | 19.06 | 0.48 |
| EntryIndex.view, "amber" typed, 1000 logins | 20.53 | 7.42 | 0.36 | 0.34 to 0.37 | 7.41 | 0.36 |
| lock: the end of an EntryIndex, 1000 logins | 159 | 12.34 | 0.08 | 0.08 to 0.08 | 16.64 | 0.10 |
| open one letter: a view and siteLabels of its 51 rows, 1000 logins | 33.23 | 23.50 | 0.71 | 0.7 to 0.91 | 22.17 | 0.66 |
| QuickStore.rebuildWith, no memo yet, 1000 logins | 3,810 | 3,134 | 0.84 | 0.84 to 0.85 | 3,247 | 0.83 |
| QuickStore.rebuildWith, a memo of all, 1000 logins | 3,720 | 2,400 | 0.65 | 0.65 to 0.66 | 2,530 | 0.65 |
| QuickStore.get, 1000 logins | 38.76 | 26.05 | 0.67 | 0.67 to 0.67 | 26.10 | 0.67 |
| QuickStore.find, 1000 logins | 38.55 | 25.78 | 0.67 | 0.67 to 0.67 | 25.89 | 0.67 |
| QuickStore.toBytes, 1000 logins | 46.61 | 11.76 | 0.25 | 0.25 to 0.26 | 11.91 | 0.25 |
| lock: QuickKeyMemo.clear, 1000 logins | 1.77 | 0.95 | 0.63 | 0.23 to 0.67 | 1.72 | 0.82 |
| Vault.unlock and the first reconcile, 10000 logins | 6,208,325 | 3,383,497 | 0.55 | 0.54 to 0.55 | 3,422,465 | 0.56 |
| reconcile again, nothing new, 10000 logins | 257,314 | 121,367 | 0.48 | 0.47 to 0.5 | 130,214 | 0.50 |
| lock: the end of a session that has read 10000 logins | 14,439 | 4,372 | 0.30 | 0.28 to 0.4 | 4,410 | 0.30 |
| VaultLog.fromBytes, 10000 logins | 29,452 | 21,944 | 0.72 | 0.71 to 0.74 | 18,378 | 0.70 |
| VaultLog.toBytes, 10000 logins | 20,615 | 19,145 | 0.91 | 0.9 to 0.95 | 16,284 | 0.88 |
| VaultLog.summary, 10000 logins | 5,737 | 2,491 | 0.42 | 0.41 to 0.44 | 1,756 | 0.41 |
| VaultLog.sketch, 10000 logins | 5,854 | 4,421 | 0.74 | 0.67 to 0.75 | 3,975 | 0.81 |
| VaultLog.fingerprint, 10000 logins | 2,114 | 1,065 | 0.49 | 0.44 to 0.5 | 967 | 0.59 |
| VaultLog.deltaPartsFor a new device, 10000 logins | 44,240 | 37,729 | 0.85 | 0.83 to 0.87 | 37,478 | 0.83 |
| VaultLog.apply to an empty log, 10000 logins | 246,966 | 79,010 | 0.32 | 0.32 to 0.38 | 77,635 | 0.31 |
| EntryIndex.init, 10000 logins | 43,548 | 30,272 | 0.70 | 0.64 to 0.71 | 30,043 | 0.70 |
| EntryIndex.view, by name, 10000 logins | 600 | 253 | 0.41 | 0.39 to 0.48 | 212 | 0.40 |
| EntryIndex.view, by date, 10000 logins | 446 | 257 | 0.49 | 0.48 to 0.66 | 225 | 0.54 |
| EntryIndex.view, a search, 10000 logins | 201 | 64.08 | 0.22 | 0.2 to 0.64 | 46.83 | 0.27 |
| EntryIndex.view, "a" typed, 10000 logins | 1,063 | 489 | 0.44 | 0.44 to 0.45 | 462 | 0.45 |
| EntryIndex.view, "mail" typed, 10000 logins | 748 | 322 | 0.43 | 0.42 to 0.43 | 318 | 0.43 |
| EntryIndex.view, "amber" typed, 10000 logins | 506 | 94.49 | 0.18 | 0.17 to 0.19 | 86.11 | 0.19 |
| lock: the end of an EntryIndex, 10000 logins | 3,292 | 259 | 0.09 | 0.08 to 0.09 | 264 | 0.08 |
| open one letter: a view and siteLabels of its 634 rows, 10000 logins | 832 | 495 | 0.55 | 0.54 to 0.61 | 402 | 0.54 |
| QuickStore.rebuildWith, no memo yet, 10000 logins | 51,564 | 42,838 | 0.84 | 0.84 to 0.85 | 45,032 | 0.86 |
| QuickStore.rebuildWith, a memo of all, 10000 logins | 48,601 | 33,205 | 0.70 | 0.69 to 0.7 | 36,450 | 0.69 |
| QuickStore.get, 10000 logins | 335 | 28.49 | 0.08 | 0.08 to 0.09 | 28.51 | 0.09 |
| QuickStore.find, 10000 logins | 333 | 27.37 | 0.07 | 0.07 to 0.09 | 28.89 | 0.10 |
| QuickStore.toBytes, 10000 logins | 786 | 317 | 0.36 | 0.33 to 0.37 | 249 | 0.36 |
| lock: QuickKeyMemo.clear, 10000 logins | 66.39 | 9.30 | 0.15 | 0.12 to 0.15 | 10.57 | 0.14 |
| a session of two devices, both sides | 2,953 | 1,895 | 0.64 | 0.63 to 0.65 | 1,868 | 0.63 |
| SecureSession.seal and open, 900 KB | 1,411 | 943 | 0.67 | 0.65 to 0.67 | 890 | 0.63 |
| an SSH signature by two devices: sign, cosign, finish | 1,919 | 958 | 0.50 | 0.5 to 0.5 | 952 | 0.50 |
| sealEmergencyKey | 112,033 | 111,485 | 1.00 | 0.98 to 1.04 | 115,961 | 1.04 |
| emergencyGalleryPicture, 1024 x 1024 | 325,535 | 233,469 | 0.78 | 0.78 to 0.9 | 316,341 | 0.79 |
| HiddenPicture.hide, 1024 x 1024 | 10,836,564 | 12,368,941 | **1.18** | 1.12 to 1.19 | 14,230,713 | **1.14** |
| EmergencyKey.fromPicture | 638,002 | 608,275 | 1.02 | 1.02 to 1.04 | 689,825 | 1.01 |

"No memo yet": every site's key is new, as at the first unlock on a device. "A search" asks one question again and again: both sides then search what the last answer left. "Typed": after a search for something else.
A lock in the app is the end of the session, of the list and of the key's memo; at 1,000 logins together 0.2 ms.

## The older ports, function by function
The `<port>-speed` program of each harness, median of three runs, on the same machine at other times and loads. Blood / Rust:

| Port | Rows | clang: median, worst | Blood's own back end: median, worst |
|---|--:|---|---|
| totp | 23 | 0.74, 1.00 | 0.68, 1.17 |
| health | 25 | 0.41, 0.77 | 0.43, 0.82 |
| item | 71 | 0.77, 1.22 | 0.77, 2.20 |
| merge | 28 | 0.67, 1.67 | 0.73, 1.60 |
| code_import | 9 | 0.95, 1.09 | 0.99, 1.16 |

Nearly all rows over 1.2 are calls of a few nanoseconds; the two that are not: an ID with much text written out (51 µs against 42, clang) and a stored entry read (1.3 µs against 1.1).
**Not measured by themselves:** login_page, password_import, list_model, csv, picture, passkey and sharing calls, backups, the activity box. Of these, the import, the list and the CSV are in the table above.
