# Speed: the app's calls, Blood beside the Rust

**Linux x86-64, one shared cloud machine (Xeon, 2.3 GHz), load under 2, 2026-12-26.** Decision 13: measured, not tuned. The Mac's first sample is in `../handoff/mac/blood-core-mac.md`; it repeats this with `mac/differential/speed.sh <folder of build.sh -o>`.

- **49 of 60 rows: Blood is as fast or faster.** Unlock 0.44 of the Rust's time, unlock with a first reconcile 0.54, a setup's end 0.10.
- **Slower by over 5%: 10 rows.** Seconds long: hiding a picture (13.7 s against 12.2). The others are under 5 ms at 1,000 logins and under 60 ms at 10,000: the list by date, a memo-less rebuild of the locked store, a lookup in it, and two calls of microseconds.
- Known cause for one of them: the list by date (and by label or username, `step6/list.md`) sorts with a call back for each pair. The others were not looked into.

µs. Each figure is the median of three runs, each the median of 21 rounds (5 for what takes over 50 ms). **Bold: over 1.05.** Rust: from owned arguments to an owned answer, **without** what UniFFI adds in the app. Blood: from the frame of the arguments to the frame of the answer, without Swift's side.
The device's key and a person's time are in neither. The library: Blood 0.0.22, sha256 `3aa04d7fdfb2b365`, clang `a018e6c1ff967bfa`. The Rust's column is of all six runs.

| Call | Rust | Blood | Blood / Rust | three runs | Blood, clang | clang / Rust |
|---|--:|--:|--:|---|--:|--:|
| totpCode | 0.36 | 0.33 | 0.93 | 0.93 to 0.93 | 0.35 | 0.95 |
| parseOtpauth | 0.48 | 0.48 | 0.99 | 0.98 to 1.39 | 0.47 | 0.97 |
| generatePassword | 1.10 | 0.40 | 0.36 | 0.35 to 0.36 | 0.40 | 0.36 |
| passwordHealth, 1,000 logins | 30,744 | 14,163 | 0.46 | 0.46 to 0.46 | 14,222 | 0.46 |
| loginsCsv, 1,000 logins | 1,384 | 1,195 | 0.86 | 0.85 to 0.86 | 1,217 | 0.88 |
| siteLabels | 0.17 | 0.82 | **4.64** | 4.61 to 4.68 | 0.81 | **4.66** |
| sealFile, 1 MB | 1,499 | 998 | 0.66 | 0.66 to 0.67 | 994 | 0.66 |
| openFile, 1 MB | 1,434 | 997 | 0.69 | 0.69 to 0.7 | 994 | 0.69 |
| planPasswordImport, 1,000 rows | 2,519 | 2,149 | 0.85 | 0.85 to 0.86 | 2,069 | 0.82 |
| a device's part of a setup: new, dealing, 3 shares | 1,492 | 300 | 0.20 | 0.2 to 0.2 | 298 | 0.20 |
| SetupSession.finalize | 15,462 | 1,541 | 0.10 | 0.1 to 0.1 | 1,547 | 0.10 |
| createVaultUnlocked | 874 | 483 | 0.55 | 0.55 to 0.55 | 483 | 0.55 |
| KeyShare.fromBytes | 138 | 118 | 0.85 | 0.85 to 0.86 | 119 | 0.86 |
| Vault.fromBytes | 2.00 | 3.96 | **1.98** | 1.91 to 1.99 | 4.04 | **2.04** |
| KeyShare.partialUnlock | 1,314 | 520 | 0.40 | 0.39 to 0.4 | 520 | 0.40 |
| Vault.unlock | 5,148 | 2,277 | 0.44 | 0.44 to 0.44 | 2,284 | 0.47 |
| Vault.sealEntry | 605 | 324 | 0.54 | 0.53 to 0.54 | 325 | 0.54 |
| Vault.unlock and the first reconcile, 1000 logins | 624,468 | 337,385 | 0.54 | 0.54 to 0.55 | 337,299 | 0.54 |
| reconcile again, nothing new, 1000 logins | 19,206 | 6,873 | 0.36 | 0.33 to 0.37 | 6,594 | 0.34 |
| VaultLog.fromBytes, 1000 logins | 1,038 | 825 | 0.67 | 0.6 to 0.69 | 616 | 0.60 |
| VaultLog.toBytes, 1000 logins | 1,247 | 781 | 0.62 | 0.52 to 0.68 | 662 | 0.54 |
| VaultLog.summary, 1000 logins | 172 | 66.08 | 0.40 | 0.38 to 0.4 | 67.87 | 0.40 |
| VaultLog.sketch, 1000 logins | 370 | 322 | 0.87 | 0.87 to 0.87 | 320 | 0.86 |
| VaultLog.fingerprint, 1000 logins | 89.06 | 78.53 | 0.88 | 0.88 to 0.88 | 78.45 | 0.88 |
| VaultLog.deltaPartsFor a new device, 1000 logins | 1,946 | 1,732 | 0.77 | 0.67 to 0.81 | 1,336 | 0.72 |
| VaultLog.apply to an empty log, 1000 logins | 21,252 | 4,510 | 0.21 | 0.2 to 0.23 | 4,250 | 0.20 |
| EntryIndex.init, 1000 logins | 2,433 | 1,825 | 0.71 | 0.71 to 0.72 | 1,745 | 0.72 |
| EntryIndex.view, by name, 1000 logins | 24.54 | 20.05 | 0.81 | 0.77 to 0.82 | 19.90 | 0.81 |
| EntryIndex.view, by date, 1000 logins | 22.91 | 64.86 | **2.80** | 2.76 to 2.83 | 72.12 | **3.14** |
| EntryIndex.view, a search, 1000 logins | 8.75 | 12.56 | **1.44** | 1.34 to 1.44 | 12.65 | **1.44** |
| QuickStore.rebuildWith, no memo yet, 1000 logins | 3,805 | 4,787 | **1.24** | 1.22 to 1.26 | 4,757 | **1.27** |
| QuickStore.rebuildWith, a memo of all, 1000 logins | 3,724 | 2,387 | 0.62 | 0.62 to 0.63 | 2,365 | 0.64 |
| QuickStore.get, 1000 logins | 38.99 | 44.06 | **1.13** | 1.13 to 1.13 | 44.27 | **1.13** |
| QuickStore.find, 1000 logins | 38.73 | 43.89 | **1.13** | 1.13 to 1.13 | 43.94 | **1.14** |
| QuickStore.toBytes, 1000 logins | 46.41 | 12.40 | 0.27 | 0.27 to 0.27 | 12.33 | 0.27 |
| Vault.unlock and the first reconcile, 10000 logins | 6,251,843 | 3,447,325 | 0.55 | 0.54 to 0.55 | 3,381,980 | 0.55 |
| reconcile again, nothing new, 10000 logins | 247,102 | 112,678 | 0.46 | 0.45 to 0.47 | 134,534 | 0.51 |
| VaultLog.fromBytes, 10000 logins | 29,566 | 20,025 | 0.68 | 0.65 to 0.7 | 22,725 | 0.74 |
| VaultLog.toBytes, 10000 logins | 19,377 | 16,641 | 0.89 | 0.86 to 0.91 | 20,160 | 0.93 |
| VaultLog.summary, 10000 logins | 5,211 | 1,888 | 0.43 | 0.43 to 0.43 | 2,903 | 0.43 |
| VaultLog.sketch, 10000 logins | 5,527 | 4,005 | 0.82 | 0.73 to 0.83 | 5,237 | 0.75 |
| VaultLog.fingerprint, 10000 logins | 1,906 | 952 | 0.60 | 0.48 to 0.6 | 1,102 | 0.49 |
| VaultLog.deltaPartsFor a new device, 10000 logins | 40,208 | 32,610 | 0.83 | 0.82 to 0.87 | 43,171 | 0.83 |
| VaultLog.apply to an empty log, 10000 logins | 246,936 | 70,030 | 0.28 | 0.28 to 0.3 | 81,281 | 0.32 |
| EntryIndex.init, 10000 logins | 42,067 | 27,253 | 0.68 | 0.66 to 0.69 | 30,456 | 0.63 |
| EntryIndex.view, by name, 10000 logins | 612 | 248 | 0.48 | 0.43 to 0.48 | 324 | 0.44 |
| EntryIndex.view, by date, 10000 logins | 479 | 1,127 | **2.62** | 2.18 to 2.63 | 1,170 | **2.11** |
| EntryIndex.view, a search, 10000 logins | 201 | 133 | 0.80 | 0.6 to 0.85 | 152 | 0.62 |
| QuickStore.rebuildWith, no memo yet, 10000 logins | 49,831 | 57,341 | **1.16** | 1.15 to 1.18 | 61,244 | **1.12** |
| QuickStore.rebuildWith, a memo of all, 10000 logins | 49,522 | 31,867 | 0.65 | 0.65 to 0.67 | 35,273 | 0.66 |
| QuickStore.get, 10000 logins | 329 | 46.49 | 0.17 | 0.12 to 0.17 | 46.77 | 0.12 |
| QuickStore.find, 10000 logins | 328 | 46.28 | 0.17 | 0.12 to 0.17 | 46.55 | 0.12 |
| QuickStore.toBytes, 10000 logins | 775 | 228 | 0.34 | 0.33 to 0.37 | 339 | 0.36 |
| a session of two devices, both sides | 3,013 | 1,900 | 0.62 | 0.62 to 0.64 | 1,878 | 0.64 |
| SecureSession.seal and open, 900 KB | 1,408 | 939 | 0.67 | 0.65 to 0.68 | 946 | 0.66 |
| an SSH signature by two devices: sign, cosign, finish | 1,909 | 961 | 0.50 | 0.5 to 0.5 | 953 | 0.50 |
| sealEmergencyKey | 112,140 | 110,293 | 0.98 | 0.97 to 0.98 | 113,529 | 1.01 |
| emergencyGalleryPicture, 1024 x 1024 | 442,093 | 363,470 | 0.81 | 0.73 to 0.88 | 362,983 | 0.79 |
| HiddenPicture.hide, 1024 x 1024 | 12,175,633 | 13,742,443 | **1.13** | 1.12 to 1.15 | 14,087,776 | **1.12** |
| EmergencyKey.fromPicture | 808,844 | 800,798 | 1.02 | 1.02 to 1.12 | 820,914 | 1.02 |

"No memo yet": every site's key is new, as at the first unlock on a device. "A search" asks one question again and again: both sides then search what the last answer left.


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
