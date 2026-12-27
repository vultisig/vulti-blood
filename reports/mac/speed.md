# Speed: the app's calls, Blood beside the Rust

**Linux x86-64, one shared cloud machine (Xeon, 2.3 GHz), load under 3, 2026-12-26.** The Mac's own times are in `../handoff/mac/`; it repeats this with `mac/differential/speed.sh <folder of build.sh -o>`.

## One save, and answers of 30 MB (2026-12-27)

**A correction: the table below was too kind to three calls.** It gives every call 64 MB of room at once. Swift gives 1 MB first and four times as much each time that is too small, and a call that finds that out at its end is made again. Asked so, a log of 10,000 logins (30 MB) was written four times:
`VaultLog.toBytes` 1.91 of the Rust's time, `deltaPartsFor` 3.24, `QuickStore.toBytes` 1.59. The Blood screens began at 64 KB: six times. Mended: these calls, `summary`, `deltaFor`, a backup's header and `VaultSlot.open` now work out how long the answer is at the least and refuse before they begin; the log and its parts are written straight into the caller's room; Swift asks for enough at once in seven calls more.
The timing program asks as Swift does now. The other rows below are not timed so yet; in one run of all of them on each back end the rows over 1.00 were those named below, the store's rebuild without its patch, and once a view by date at 1,000 logins (1.08, clang).

**What the Swift app does in the core for one save** (`3f6bfc16`): `VaultOps.save` seals the entry, adds it to the log and reconciles (`VaultOps.swift:111`, `:104`); `VaultStore.save` opens the slot on the disk to see whether it has a newer key share (`Storage.swift:486`), makes the log into bytes (`:455`), seals the slot (`:474`) and makes the log into bytes again for its copy (`:547`); the list then makes its index (`HeldList.swift:68`).
ms; Rust: mean of three runs; Blood, own back end: mean of two; clang: one. As Swift asks. Linux, the machine busier than for the table below. Without the disk, base64 and the slot's JSON, which are the app's.

| | Rust | Blood | Blood / Rust | Blood, clang | clang / Rust |
|---|--:|--:|--:|--:|--:|
| one save: UnlockedVault.sealEntry, 1000 logins | 0.6 | 0.3 | 0.53 to 0.53 | 0.3 | 0.52 |
| one save: reconcile with one login changed, 1000 logins | 25.3 | 10.5 | 0.40 to 0.41 | 9.6 | 0.39 |
| one save: VaultSlot.open, 1000 logins | 4.2 | 2.4 | 0.55 to 0.58 | 2.2 | 0.54 |
| one save: VaultSlot.seal, 1000 logins | 4.5 | 2.1 | 0.46 to 0.48 | 2.0 | 0.46 |
| one save: entryIndex of the new list, 1000 logins | 1.6 | 1.4 | 0.84 to 0.88 | 1.3 | 0.86 |
| one save, all of it, 1000 logins | 49.4 | 24.2 | 0.47 to 0.49 | 21.8 | 0.45 |
| VaultLog.toBytes, 10000 logins | 40.0 | 39.5 | 0.85 to 1.01 | 23.2 | 0.64 |
| VaultLog.deltaPartsFor a new device, 10000 logins | 52.0 | 69.3 | 1.18 to 1.26 | 33.5 | 0.80 |
| one save: UnlockedVault.sealEntry, 10000 logins | 0.9 | 0.6 | 0.60 to 0.62 | 0.5 | 0.59 |
| one save: reconcile with one login changed, 10000 logins | 284 | 173 | 0.55 to 0.60 | 142 | 0.55 |
| one save: VaultSlot.open, 10000 logins | 103 | 49.1 | 0.45 to 0.50 | 51.5 | 0.51 |
| one save: VaultSlot.seal, 10000 logins | 117 | 50.4 | 0.42 to 0.45 | 55.1 | 0.46 |
| one save: entryIndex of the new list, 10000 logins | 28.8 | 17.3 | 0.57 to 0.61 | 14.8 | 0.54 |
| one save, all of it, 10000 logins | 625 | 381 | 0.57 to 0.61 | 320 | 0.55 |
| QuickStore.toBytes, 10000 logins | 12.4 | 8.9 | 0.57 to 0.72 | 6.9 | 0.77 |

- **No call of a save is slower than the Rust's but the log's bytes, and that by where its memory comes from:** 0.64 to 1.28 from run to run, 21 to 48 ms on both sides. Into a room that is there already it takes about 9 ms; the rest is the system handing out 30 MB of new pages.
- **`deltaPartsFor`**, a first sync and no save: between 0.97 and 1.26 on the own back end, 0.80 on clang, for the same reason.
- **Is the work needed for one changed login?** The Swift app pays all of it too, so it is parity, not a fault of the port. `reconcile` goes over all records (a changed login can be a duplicate, a save that waits, a retirement); the bytes, the seal and the opening are of the whole vault because the slot is one sealed blob ("so this writes all of it", `Storage.swift`). Anything less is another design of the file or of reconcile: a proposal for the owner.
- **Where the Blood screens can do less for the same bytes on the disk:** ask for the log with the room of the last one and a little more, not 64 KB. They already make it once where Swift does twice.

## All calls

**The library measured: main at `5bfb6795` with `step7/quick-rebuild.patch`,** which is reviewed and waits to be put on main. Without `step7/picture-speed.patch`, and from before the wipe in picture_key's decoder (`5a31fc21`). Own back end sha256 `9e00277452c9c04f`, clang `96794cf0aabf1122`.

- **69 of 74 rows: Blood is as fast or faster.** 2 more are within 5%, 3 slower by more. Unlock 0.46 of the Rust's time, unlock with a first reconcile 0.53 to 0.55, a lock 0.28 to 0.31, words typed at 10,000 logins 0.18 to 0.44.
- **The `QuickStore` rows are right now.** Before, the made-up logins had `quick` off and the store was nearly empty. A whole rebuild of 10,000 logins: 0.99 of the Rust's time at the first unlock on a device, 0.70 with the memo. **On main without the patch it is still 1.6 to 2 times.**

Every row over 1.00, on either back end:

| Row | own | clang | Cause | Whose |
|---|--:|--:|---|---|
| `Vault.fromBytes` | 1.60 | 1.60 | reading 7 KB of JSON: 1.2 µs more, once a vault is opened | the port `blood/shares` (its JSON reader) |
| `HiddenPicture.hide` | 1.13 | 1.13 | the transform and the blur; with the waiting patch 1.05 and 1.06, two runs | the port `blood/picture_key` |
| `siteLabels` | 1.06 | 0.99 | 0.01 µs | this library |
| `EmergencyKey.fromPicture` | 1.03 | 1.02 | the same transform; between 0.96 and 1.05 from run to run | the port `blood/picture_key` |
| `loginsCsv` | 1.01 | 1.02 | short secrets in blocks of their own (0.88 before that). Kept: it leaves no short password behind | this library |
| `sealEmergencyKey` | 1.00 | 1.04 | the slow password hash, equal by design | the port `blood/emergency` |

**Changed by 0.05 or more since the last table, on both back ends or in one direction:** `loginsCsv` 1.08 to 1.01, `HiddenPicture.hide` 1.18 to 1.13. The rows of the log and the end of a session at 1,000 logins moved by 0.05 to 0.10 up on one back end and down on the other: that is the machine, not the code.

**Beside the Mac** (`../handoff/mac/first-build-attempt-4.md`, `blood-core-mac.md`; Apple M5 Max, fork 0.0.23, an older core without the patch). Blood / Rust:

| | here | the Mac's | |
|---|--:|--:|---|
| the whole rebuild, 10,000 logins | 0.70 to 0.99 | 1.26 (1,064 ms against 843) | the lists kept sorted by inserting; mended by the patch, not timed there yet. The port `blood/quick` |
| "mail" typed, 10,000 logins | 0.44 (0.33 ms against 0.78) | 2.1 (0.72 ms against 0.34) | **not explained.** There with Swift's reading of the answer, here without. Either that, or the code for arm64 |
| "a" / "amber" typed, 10,000 logins | 0.44 / 0.18 | 1.4 / 0.57 | the same question |
| one letter opened, 10,000 logins | 0.55 (0.5 ms against 0.9) | 1.39 (983 ms against 709) | SwiftUI goes over the list twice in both apps; on Blood the second time falls inside what is timed. Not the core |
| lock, 1,000 logins | 0.28 (0.25 ms against 0.91) | 2.1 (901 ms against 433) | SwiftUI takes the list down; no sample in the core |
| `Vault.unlock` | 0.46 | 0.43 | |
| `Vault.fromBytes` | 1.60 | 2.21 | 1.6 µs more there |
| `siteLabels` | 1.06 | 2.24 | 0.2 µs more there; the Mac's came before the timing program was mended (it counted 0.6 µs of its own a call) |
| `HiddenPicture.hide` | 1.13 | 1.15 | |

**Search on the Mac, found by `../handoff/mac/speed-mac.md`:** in the core alone "mail" 1.13 and "a" 1.44 at 10,000 logins, 1.48 and 1.46 at 1,000. After each hit `Pieces.find` halved all the rows still to come to find the one it was in, while it is nearly always the next. It steps on from the last one now and halves only between its last two steps. Here that changes nothing that can be measured (0.45 and 0.44 before and after), so **whether it mends the Mac is not known until it is timed there.** The rest of "mail" is `std.bytes.find` on arm64 (the fork's) and Swift reading the answer.

**The 1 MB answer buffer** gains less than was written here: Swift keeps a buffer that has grown, so only the first long answer of each thread was ever worked out twice. No repeated search is faster by it, as the Mac found.

**Changed since the first table:** the list by date sorts by number, without a call back for each pair (2.80 to 0.80); a search looks at what the last one left first (1.44 to 0.62); the locked store works out a site's point once, not twice.
The first table also counted the timing program's own work as Blood's, about 0.6 µs a call: that was most of `siteLabels` (4.64).

µs. Each figure is the median of three runs, each the median of 21 rounds (5 for what takes over 50 ms; up to 201 for a lock and for words typed, each on a new object). **Bold: over 1.05.** Rust: from owned arguments to an owned answer, **without** what UniFFI adds in the app.
Blood: from the frame of the arguments to the frame of the answer, without Swift's side. The device's key and a person's time are in neither. Blood 0.0.22. The Rust's column is of all six runs.

| Call | Rust | Blood | Blood / Rust | three runs | Blood, clang | clang / Rust |
|---|--:|--:|--:|---|--:|--:|
| totpCode | 0.36 | 0.27 | 0.80 | 0.74 to 0.86 | 0.28 | 0.78 |
| parseOtpauth | 0.45 | 0.41 | 0.91 | 0.91 to 1.0 | 0.41 | 0.92 |
| generatePassword | 1.09 | 0.37 | 0.34 | 0.33 to 0.38 | 0.38 | 0.34 |
| passwordHealth, 1,000 logins | 31,507 | 14,791 | 0.46 | 0.45 to 0.46 | 14,242 | 0.46 |
| loginsCsv, 1,000 logins | 1,413 | 1,449 | 1.01 | 1.0 to 1.05 | 1,428 | 1.02 |
| siteLabels | 0.17 | 0.18 | **1.06** | 1.06 to 1.06 | 0.17 | 0.99 |
| sealFile, 1 MB | 1,503 | 1,000 | 0.66 | 0.65 to 0.67 | 989 | 0.66 |
| openFile, 1 MB | 1,438 | 999 | 0.69 | 0.68 to 0.7 | 982 | 0.69 |
| planPasswordImport, 1,000 rows | 2,527 | 2,250 | 0.90 | 0.88 to 0.9 | 2,114 | 0.84 |
| a device's part of a setup: new, dealing, 3 shares | 1,503 | 297 | 0.20 | 0.2 to 0.2 | 292 | 0.19 |
| SetupSession.finalize | 15,605 | 1,595 | 0.10 | 0.09 to 0.1 | 1,544 | 0.10 |
| createVaultUnlocked | 878 | 480 | 0.55 | 0.54 to 0.55 | 481 | 0.55 |
| KeyShare.fromBytes | 139 | 117 | 0.84 | 0.84 to 0.91 | 116 | 0.84 |
| Vault.fromBytes | 2.04 | 3.23 | **1.60** | 1.26 to 1.62 | 3.29 | **1.60** |
| KeyShare.partialUnlock | 1,331 | 522 | 0.39 | 0.39 to 0.39 | 521 | 0.39 |
| Vault.unlock | 5,161 | 2,294 | 0.46 | 0.44 to 0.46 | 2,285 | 0.44 |
| Vault.sealEntry | 611 | 326 | 0.53 | 0.49 to 0.53 | 327 | 0.53 |
| Vault.unlock and the first reconcile, 1000 logins | 632,170 | 349,854 | 0.53 | 0.51 to 0.54 | 340,920 | 0.54 |
| reconcile again, nothing new, 1000 logins | 19,091 | 7,609 | 0.37 | 0.37 to 0.4 | 6,690 | 0.35 |
| lock: the end of a session that has read 1000 logins | 914 | 254 | 0.28 | 0.22 to 0.29 | 190 | 0.21 |
| VaultLog.fromBytes, 1000 logins | 1,049 | 706 | 0.65 | 0.61 to 0.68 | 627 | 0.60 |
| VaultLog.toBytes, 1000 logins | 1,210 | 756 | 0.63 | 0.54 to 0.65 | 666 | 0.54 |
| VaultLog.summary, 1000 logins | 175 | 72.48 | 0.40 | 0.37 to 0.41 | 68.59 | 0.40 |
| VaultLog.sketch, 1000 logins | 372 | 326 | 0.86 | 0.85 to 0.87 | 322 | 0.86 |
| VaultLog.fingerprint, 1000 logins | 90.08 | 78.98 | 0.88 | 0.83 to 0.89 | 79.00 | 0.88 |
| VaultLog.deltaPartsFor a new device, 1000 logins | 1,954 | 1,563 | 0.77 | 0.76 to 0.81 | 1,382 | 0.71 |
| VaultLog.apply to an empty log, 1000 logins | 20,946 | 5,120 | 0.23 | 0.23 to 0.25 | 4,262 | 0.20 |
| EntryIndex.init, 1000 logins | 2,453 | 1,932 | 0.76 | 0.75 to 0.78 | 1,839 | 0.76 |
| EntryIndex.view, by name, 1000 logins | 25.34 | 16.19 | 0.54 | 0.49 to 0.62 | 15.24 | 0.61 |
| EntryIndex.view, by date, 1000 logins | 23.76 | 18.96 | 0.79 | 0.69 to 0.81 | 20.04 | 0.84 |
| EntryIndex.view, a search, 1000 logins | 8.73 | 5.57 | 0.64 | 0.57 to 0.64 | 5.51 | 0.63 |
| EntryIndex.view, "a" typed, 1000 logins | 53.97 | 28.74 | 0.53 | 0.53 to 0.73 | 29.11 | 0.54 |
| EntryIndex.view, "mail" typed, 1000 logins | 38.50 | 16.90 | 0.45 | 0.44 to 0.6 | 17.23 | 0.45 |
| EntryIndex.view, "amber" typed, 1000 logins | 21.79 | 7.47 | 0.35 | 0.34 to 0.52 | 7.73 | 0.35 |
| lock: the end of an EntryIndex, 1000 logins | 159 | 17.27 | 0.11 | 0.09 to 0.13 | 13.70 | 0.09 |
| open one letter: a view and siteLabels of its 51 rows, 1000 logins | 34.20 | 30.32 | 0.69 | 0.63 to 0.88 | 23.30 | 0.68 |
| QuickStore.rebuildWith, no memo yet, 1000 logins | 39,760 | 36,508 | 0.90 | 0.85 to 0.91 | 34,207 | 0.87 |
| QuickStore.rebuildWith, a memo of all, 1000 logins | 39,140 | 26,711 | 0.65 | 0.61 to 0.66 | 24,834 | 0.64 |
| QuickStore.get, 1000 logins | 408 | 35.63 | 0.07 | 0.07 to 0.09 | 30.06 | 0.10 |
| QuickStore.find, 1000 logins | 377 | 32.09 | 0.07 | 0.07 to 0.09 | 28.40 | 0.09 |
| QuickStore.toBytes, 1000 logins | 587 | 364 | 0.56 | 0.48 to 0.58 | 256 | 0.45 |
| lock: QuickKeyMemo.clear, 1000 logins | 66.89 | 5.55 | 0.08 | 0.08 to 0.09 | 4.51 | 0.07 |
| Vault.unlock and the first reconcile, 10000 logins | 6,387,678 | 3,563,246 | 0.55 | 0.52 to 0.55 | 3,439,061 | 0.54 |
| reconcile again, nothing new, 10000 logins | 261,585 | 151,344 | 0.51 | 0.51 to 0.53 | 118,630 | 0.49 |
| lock: the end of a session that has read 10000 logins | 14,142 | 4,340 | 0.31 | 0.29 to 0.33 | 4,000 | 0.29 |
| VaultLog.fromBytes, 10000 logins | 28,589 | 23,784 | 0.70 | 0.7 to 0.72 | 17,579 | 0.67 |
| VaultLog.toBytes, 10000 logins | 19,834 | 17,790 | 0.90 | 0.89 to 0.95 | 16,464 | 0.91 |
| VaultLog.summary, 10000 logins | 5,808 | 2,520 | 0.46 | 0.43 to 0.47 | 2,437 | 0.42 |
| VaultLog.sketch, 10000 logins | 6,023 | 4,736 | 0.74 | 0.73 to 0.82 | 4,226 | 0.75 |
| VaultLog.fingerprint, 10000 logins | 2,101 | 1,100 | 0.51 | 0.49 to 0.61 | 1,031 | 0.51 |
| VaultLog.deltaPartsFor a new device, 10000 logins | 47,894 | 42,519 | 0.86 | 0.84 to 0.87 | 32,089 | 0.83 |
| VaultLog.apply to an empty log, 10000 logins | 253,138 | 84,697 | 0.33 | 0.33 to 0.33 | 67,941 | 0.29 |
| EntryIndex.init, 10000 logins | 49,148 | 32,268 | 0.61 | 0.6 to 0.67 | 27,515 | 0.72 |
| EntryIndex.view, by name, 10000 logins | 653 | 276 | 0.39 | 0.39 to 0.4 | 235 | 0.38 |
| EntryIndex.view, by date, 10000 logins | 484 | 254 | 0.54 | 0.5 to 0.55 | 208 | 0.48 |
| EntryIndex.view, a search, 10000 logins | 238 | 56.49 | 0.24 | 0.23 to 0.29 | 43.70 | 0.22 |
| EntryIndex.view, "a" typed, 10000 logins | 1,096 | 500 | 0.44 | 0.44 to 0.48 | 477 | 0.44 |
| EntryIndex.view, "mail" typed, 10000 logins | 781 | 332 | 0.44 | 0.4 to 0.46 | 315 | 0.44 |
| EntryIndex.view, "amber" typed, 10000 logins | 540 | 98.33 | 0.18 | 0.18 to 0.24 | 94.47 | 0.18 |
| lock: the end of an EntryIndex, 10000 logins | 3,624 | 299 | 0.08 | 0.08 to 0.08 | 251 | 0.08 |
| open one letter: a view and siteLabels of its 634 rows, 10000 logins | 921 | 507 | 0.55 | 0.52 to 0.57 | 484 | 0.53 |
| QuickStore.rebuildWith, no memo yet, 10000 logins | 439,246 | 440,008 | 0.99 | 0.98 to 1.01 | 396,943 | 0.96 |
| QuickStore.rebuildWith, a memo of all, 10000 logins | 431,299 | 315,574 | 0.70 | 0.68 to 0.71 | 287,531 | 0.66 |
| QuickStore.get, 10000 logins | 7,748 | 94.59 | 0.01 | 0.01 to 0.01 | 61.39 | 0.01 |
| QuickStore.find, 10000 logins | 7,349 | 82.19 | 0.01 | 0.01 to 0.01 | 54.06 | 0.01 |
| QuickStore.toBytes, 10000 logins | 14,458 | 9,179 | 0.61 | 0.57 to 0.66 | 7,074 | 0.59 |
| lock: QuickKeyMemo.clear, 10000 logins | 1,074 | 154 | 0.14 | 0.09 to 0.16 | 76.92 | 0.07 |
| a session of two devices, both sides | 3,039 | 1,889 | 0.62 | 0.6 to 0.63 | 1,811 | 0.60 |
| SecureSession.seal and open, 900 KB | 1,425 | 985 | 0.68 | 0.67 to 0.68 | 927 | 0.65 |
| an SSH signature by two devices: sign, cosign, finish | 1,918 | 958 | 0.51 | 0.5 to 0.51 | 951 | 0.50 |
| sealEmergencyKey | 111,701 | 110,112 | 1.00 | 0.99 to 1.0 | 116,099 | 1.04 |
| emergencyGalleryPicture, 1024 x 1024 | 437,017 | 356,220 | 0.79 | 0.78 to 0.79 | 363,749 | 0.84 |
| HiddenPicture.hide, 1024 x 1024 | 12,349,660 | 15,250,894 | **1.13** | 1.09 to 1.22 | 13,612,378 | **1.13** |
| EmergencyKey.fromPicture | 783,763 | 831,649 | 1.03 | 0.96 to 1.05 | 793,281 | 1.02 |

"No memo yet": every site's key is new, as at the first unlock on a device. "A search" asks one question again and again: both sides then search what the last answer left. "Typed": after a search for something else.
A lock in the app is the end of the session, of the list and of the key's memo; at 1,000 logins together 0.3 ms.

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
