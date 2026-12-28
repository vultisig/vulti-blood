# Speed: the app's calls, Blood beside the Rust

**Linux x86-64, one shared cloud machine (Xeon, 2.3 GHz), load under 3, 2026-12-26.** The Mac's own times are in `../handoff/mac/`; it repeats this with `mac/differential/speed.sh <folder of build.sh -o>`.

## The first reconcile, and a correction (2026-12-27)

**The first reconcile of an unlock is most of what a person waits for: 10,000 logins now 0.81 s, unlock included, against 6.2 s in the Rust (0.14); it was 3.5 s (0.55).** Records are opened on all cores and kept in the log's order; what the recipient's secret gives (its ML-KEM key, its point) is made once for the call. No format, primitive or random byte is other. On one core: 0.43 (1,000 logins). Four cores here; not timed on a Mac.
The app cannot open only what its first screen needs: `VaultSession.open` (`VaultSession.swift:69`) reconciles the whole log and hands over every entry, and names lie inside the sealed records. A store of names would be a new format: for the owner.

**A correction: `speed.sh` could time an older library.** Cargo does not see that a library built again into the same folder has changed, and ran the program linked to the one before. Mended in `b254c9b7`: the library's hash is part of the build. Every figure published here before that, and every run of the Mac's into a folder used before, is in doubt. All rows below are timed again, three runs on each back end.
What was wrong by it or has changed since: `loginsCsv` was 1.25, not 1.01 (names in blocks of their own); `VaultLog.toBytes` at 10,000 is 0.59, not 0.64 to 1.28, and `deltaPartsFor` is under 1 too; the end of a session at 10,000 logins is 0.54, not 0.31 (6.5 ms; names are wiped too); "a" typed is 0.27, not 0.44.

## Two calls for the app's save (2026-12-27)

- **`vaultSlotSealLog`,** on main: a slot sealed from its JSON before the log, the log's bytes and the JSON after it. For a log of 30 MB 36 to 39 ms with the base64, where the seal of a JSON that is made already takes 35 to 37 (clang 50 to 53, 37 to 49). The app has no base64, no JSON of 40 MB and no wipe of either. The Swift app does not call it.
- **The names' points,** on main: the memo keeps in memory the point of each site's name (HashToCurve, no key in it), so a rebuild with nothing new hashes nothing. 10,000 logins with a memo of all: **0.24 to 0.30 of the Rust's time, not 0.70** (115 to 147 ms, not 285 to 310); with none yet 0.84 to 1.00, as before. Same bytes out.
  For the owner: site names are private, and the Rust's memo does not hold them. They are never in the sealed memo; they are wiped at a clear, at a lock and when their block grows (the search of memory finds one copy while the memo lives and none after). They are found by comparing bytes, whose time depends on them; an open vault compares the same names in its list and its log already.

## Three calls without a wipe of the stack, with the proof of each (2026-12-28)

A wipe may go only where the optimised code provably loads no secret. READ, call by call, in three builds: x86-64 on both back ends, arm64 (Linux) on Blood's own. Each load that is not from the call's own frame or the runtime's guard (thread data) is here. **The compiler of all three: 0.0.22.** The apps ship by the fork's 0.0.25, which is not read yet, nor the Mac's own object. `mac/blood-ffi/loads.sh <library>` reads it again in any build, x86-64 and arm64, both the function C calls and the one the app calls, and fails where a call loads more: that call then gets its wipe back.

| Call | What it loads or hands on | x86-64 own, clang | arm64 |
|---|---|---|---|
| `KeyShare.deviceId` | the object: the address of the share's block and two lengths | `0x20(%rax)`, `0x28(%rax)` | `[x8, #0x20]!`, `[x8, #0x8]` |
| | the share: one byte, its number | `movzbl 0x151(%rcx),%eax` | `ldrb w8, [x9, #0x151]` |
| `KeyShare.epoch` | the object: the same | the same | the same |
| | the share: one word, the epoch | `mov 0xc8(%rcx),%eax` | `ldr w8, [x9, #0xc8]` |
| `newPqIdentitySeed` | nothing of the 32 bytes: `getentropy` is called with the caller's room, which is not read after it | `fill_bytes`: `getentropy`, at a refusal `memset` | the same two calls |

The code between is the lease of a numbered object, which copies those three words, and the guard that keeps a trap from ending the app.
RAN: `residue_key.c` looks through the stack after both reads, both back ends: nothing. The seed cannot be looked for so: nobody knows it before.
**The seven other calls that read a public part, and `nextCosignerId` and `shareCosigners`, keep their wipe:** nobody read their code. The search finds nothing after them without it either.

What made it possible: `std.hot` moves an object that it lends to the stack and back, whole, so a share held as it was lay there in clang's build whatever was read. The object is the address of a block with the share in it now (`Key.one`), wiped in that block before it is given back.

Instructions for one call, x86-64, own back end (callgrind, 1,000 calls), beside Wear OS's ratios (`../wear/linux.md`, arm64):

| | Before | Now | Blood / Rust there, before | Now, estimated |
|---|--:|--:|--:|--:|
| `deviceId`, `epoch` | 10,035, 10,070 | **362** | 41 | 1.5 to 4 |
| `newPqIdentitySeed` | 99,172 | **288** | 1.34 | under 1 |
| `splitQr` | 3,161 | 2,154 | 1.34 | 0.9 |

`deviceId` and `epoch` stay over the Rust's 100: 115 are the lease, 110 the guard, the rest the export. `splitQr` never had a wipe of the stack; it copies the offer once, to the caller, no longer three times, so two wipes of copies went with the copies.

## `newLogin` (2026-12-28)

1.23 of the Rust's time on a Mac, 1.81 on Windows. Here 0.82, now 0.60 to 0.75 (1.37 µs, now 1.0 to 1.6; 20,000 instructions, now 11,000), so about a quarter less; the Mac has to measure it. The site was cleaned twice, and the password and the notes are written where they stay now.
The wipe of the stack after it is 3 KB, not 8. That is by the search, not by a proof: with 1 KB `residue_calls` finds the password, with 3 KB nothing, both back ends. An entry takes over a kilobyte in the call's own frame.

## Calls that wipe what they were given (2026-12-27)

µs, Linux, own back end / clang. `totpFromSecret` 0.94 to 0.95 / 0.85 to 0.89 of the Rust's time, `normalizeVaultName` 0.69 to 0.78 / 0.75 to 0.78, `newLogin` 0.76 / 0.76, `parseOtpauth` 0.80 / 0.77. `siteLabels`, once 1.11, is 0.93 to 0.94 / 0.85 to 0.88: a site in ASCII is made small once, not twice.
The first two were 1.29 and 1.38 when their stack was written over with 8 KB. Now the texts are written where they stay and are wiped there, the answer goes straight to the caller, and 1 KB is enough (`residue_calls.c` looks).

## One save, and answers of 30 MB (2026-12-27)

**A correction: the table below was too kind to three calls.** It gives every call 64 MB of room at once. Swift gives 1 MB first and four times as much each time that is too small, and a call that finds that out at its end is made again. Asked so, a log of 10,000 logins (30 MB) was written four times:
`VaultLog.toBytes` 1.91 of the Rust's time, `deltaPartsFor` 3.24, `QuickStore.toBytes` 1.59. The Blood screens began at 64 KB: six times. Mended: these calls, `summary`, `deltaFor`, a backup's header and `VaultSlot.open` now work out how long the answer is at the least and refuse before they begin; the log and its parts are written straight into the caller's room; Swift asks for enough at once in seven calls more.
The timing program asks as Swift does now.

**What the Swift app does in the core for one save** (`3f6bfc16`): `VaultOps.save` seals the entry, adds it to the log and reconciles (`VaultOps.swift:111`, `:104`); `VaultStore.save` opens the slot on the disk to see whether it has a newer key share (`Storage.swift:486`), makes the log into bytes (`:455`), seals the slot (`:474`) and makes the log into bytes again for its copy (`:547`); the list then makes its index (`HeldList.swift:68`).
µs, timed as the table of all calls below. Without the disk, base64 and the slot's JSON, which are the app's.

Since then, branch `vulti-wip/packed-log` (two runs of the rows at 10,000 logins, own back end): `EntryIndex.init` 0.57 and 0.56 (0.63 the run before it), `entryIndex` of a save's new list 0.39 and 0.32 (0.49), `VaultLog` rows 0.28 to 0.81, first reconcile 0.16, one save in all 0.50 and 0.56. The index sorts by a text's first eight bytes and compares the whole only where those are alike, and copies a name once when nothing in it changes.

| Call | Rust | Blood | Blood / Rust | three runs | Blood, clang | clang / Rust |
|---|--:|--:|--:|---|--:|--:|
| one save: UnlockedVault.sealEntry, 1000 logins | 623 | 326 | 0.53 | 0.53 to 0.54 | 328 | 0.53 |
| one save: reconcile with one login changed, 1000 logins | 26,063 | 10,355 | 0.41 | 0.39 to 0.43 | 11,372 | 0.44 |
| one save: VaultSlot.open, 1000 logins | 4,141 | 2,238 | 0.56 | 0.55 to 0.57 | 2,356 | 0.57 |
| one save: VaultSlot.seal, 1000 logins | 4,492 | 2,069 | 0.47 | 0.46 to 0.49 | 2,143 | 0.47 |
| one save: entryIndex of the new list, 1000 logins | 1,672 | 1,403 | 0.86 | 0.84 to 0.88 | 1,391 | 0.83 |
| one save, all of it, 1000 logins | 50,501 | 24,616 | 0.49 | 0.45 to 0.5 | 23,960 | 0.48 |
| one save: UnlockedVault.sealEntry, 10000 logins | 813 | 487 | 0.60 | 0.6 to 0.6 | 485 | 0.60 |
| one save: reconcile with one login changed, 10000 logins | 253,410 | 133,501 | 0.55 | 0.54 to 0.61 | 165,619 | 0.62 |
| one save: VaultSlot.open, 10000 logins | 93,643 | 36,156 | 0.40 | 0.4 to 0.41 | 43,788 | 0.42 |
| one save: VaultSlot.seal, 10000 logins | 102,009 | 40,869 | 0.42 | 0.4 to 0.43 | 45,440 | 0.42 |
| one save: entryIndex of the new list, 10000 logins | 25,053 | 14,767 | 0.63 | 0.58 to 0.63 | 15,346 | 0.57 |
| one save, all of it, 10000 logins | 553,512 | 287,926 | 0.54 | 0.54 to 0.56 | 326,485 | 0.56 |

- **No call of a save is slower than the Rust's.**
- **Is the work needed for one changed login?** The Swift app pays all of it too, so it is parity, not a fault of the port. `reconcile` goes over all records (a changed login can be a duplicate, a save that waits, a retirement); the bytes, the seal and the opening are of the whole vault because the slot is one sealed blob ("so this writes all of it", `Storage.swift`). Anything less is another design of the file or of reconcile: a proposal for the owner.
- **Where the Blood screens can do less for the same bytes on the disk:** ask for the log with the room of the last one and a little more, not 64 KB. They already make it once where Swift does twice.

## All calls

**The library measured: `b254c9b7`,** with the rebuild and the vault's-end patches, without `step7/picture-speed.patch`. `loginsCsv` alone is of the mend after it.

**81 of 86 rows at or under 1.00 on the own back end, the same 81 on clang; with `loginsCsv` mended, four stay over 1.02:**

| Row | own | clang | Cause | Whose |
|---|--:|--:|---|---|
| `HiddenPicture.hide` | 1.18 | 1.21 | the transform and the blur; the waiting patch gave 1.05 | the port `blood/picture_key` |
| `siteLabels` | 1.11 | 1.04 | 0.01 µs of 0.17 | this library |
| `sealEmergencyKey` | 1.07 | 1.11 | the slow password hash, equal by design; on the machine alone 1.00 and 1.04 | the port `blood/emergency` |
| `EmergencyKey.fromPicture` | 1.02 | 1.08 | the same transform | the port `blood/picture_key` |
| `loginsCsv` | 1.01 | 1.02 | was 1.25: 1,000 entries at once overflowed the allocator's cache of small blocks; now 32 at a time | this library |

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
| totpCode | 0.38 | 0.27 | 0.72 | 0.71 to 0.72 | 0.28 | 0.75 |
| parseOtpauth | 0.47 | 0.41 | 0.90 | 0.9 to 0.9 | 0.40 | 0.86 |
| generatePassword | 1.06 | 0.39 | 0.36 | 0.36 to 0.37 | 0.39 | 0.36 |
| passwordHealth, 1,000 logins | 30,640 | 14,139 | 0.46 | 0.46 to 0.46 | 14,154 | 0.46 |
| loginsCsv, 1,000 logins | 1,336 | 1,337 | 1.01 | one run, after the table | 1,369 | 1.02 |
| siteLabels | 0.17 | 0.18 | **1.11** | 1.11 to 1.11 | 0.17 | 1.04 |
| sealFile, 1 MB | 1,498 | 981 | 0.66 | 0.65 to 0.66 | 983 | 0.66 |
| openFile, 1 MB | 1,429 | 992 | 0.70 | 0.69 to 0.7 | 986 | 0.68 |
| planPasswordImport, 1,000 rows | 2,509 | 2,154 | 0.86 | 0.86 to 0.87 | 2,153 | 0.85 |
| a device's part of a setup: new, dealing, 3 shares | 1,489 | 295 | 0.20 | 0.2 to 0.2 | 294 | 0.20 |
| SetupSession.finalize | 15,393 | 1,537 | 0.10 | 0.1 to 0.1 | 1,540 | 0.10 |
| createVaultUnlocked | 873 | 478 | 0.55 | 0.55 to 0.55 | 484 | 0.55 |
| KeyShare.fromBytes | 138 | 115 | 0.82 | 0.82 to 0.84 | 116 | 0.83 |
| Vault.fromBytes | 2.01 | 1.15 | 0.57 | 0.57 to 0.57 | 1.17 | 0.58 |
| KeyShare.partialUnlock | 1,295 | 507 | 0.40 | 0.4 to 0.4 | 522 | 0.40 |
| Vault.unlock | 5,008 | 2,291 | 0.46 | 0.45 to 0.47 | 2,285 | 0.45 |
| Vault.sealEntry | 606 | 324 | 0.54 | 0.54 to 0.54 | 325 | 0.54 |
| Vault.unlock and the first reconcile, 1000 logins | 622,167 | 79,414 | 0.13 | 0.13 to 0.16 | 79,759 | 0.13 |
| reconcile again, nothing new, 1000 logins | 19,939 | 6,961 | 0.36 | 0.32 to 0.39 | 7,619 | 0.38 |
| lock: the end of a session that has read 1000 logins | 919 | 223 | 0.25 | 0.24 to 0.28 | 258 | 0.28 |
| VaultLog.fromBytes, 1000 logins | 1,044 | 626 | 0.60 | 0.59 to 0.61 | 638 | 0.61 |
| VaultLog.toBytes, 1000 logins | 1,152 | 427 | 0.38 | 0.37 to 0.43 | 490 | 0.43 |
| VaultLog.summary, 1000 logins | 182 | 64.32 | 0.36 | 0.35 to 0.36 | 63.79 | 0.35 |
| VaultLog.sketch, 1000 logins | 370 | 321 | 0.87 | 0.87 to 0.87 | 322 | 0.86 |
| VaultLog.fingerprint, 1000 logins | 89.50 | 78.35 | 0.88 | 0.87 to 0.9 | 78.54 | 0.87 |
| VaultLog.deltaPartsFor a new device, 1000 logins | 1,985 | 740 | 0.38 | 0.37 to 0.45 | 850 | 0.43 |
| VaultLog.apply to an empty log, 1000 logins | 21,519 | 4,215 | 0.20 | 0.19 to 0.24 | 4,941 | 0.23 |
| EntryIndex.init, 1000 logins | 2,692 | 2,065 | 0.75 | 0.75 to 0.76 | 2,019 | 0.75 |
| EntryIndex.view, by name, 1000 logins | 25.87 | 15.19 | 0.60 | 0.59 to 0.6 | 15.80 | 0.61 |
| EntryIndex.view, by date, 1000 logins | 23.15 | 19.26 | 0.85 | 0.8 to 0.89 | 19.48 | 0.82 |
| EntryIndex.view, a search, 1000 logins | 8.82 | 5.47 | 0.62 | 0.62 to 0.62 | 5.65 | 0.64 |
| EntryIndex.view, "a" typed, 1000 logins | 54.44 | 19.77 | 0.36 | 0.36 to 0.37 | 19.78 | 0.36 |
| EntryIndex.view, "mail" typed, 1000 logins | 38.20 | 15.11 | 0.40 | 0.4 to 0.4 | 15.22 | 0.40 |
| EntryIndex.view, "amber" typed, 1000 logins | 19.77 | 7.58 | 0.38 | 0.37 to 0.38 | 7.71 | 0.39 |
| lock: the end of an EntryIndex, 1000 logins | 179 | 17.95 | 0.10 | 0.07 to 0.1 | 13.76 | 0.08 |
| open one letter: a view and siteLabels of its 51 rows, 1000 logins | 34.51 | 23.60 | 0.68 | 0.68 to 0.69 | 23.58 | 0.68 |
| QuickStore.rebuildWith, no memo yet, 1000 logins | 39,911 | 36,996 | 0.92 | 0.88 to 0.92 | 36,220 | 0.90 |
| QuickStore.rebuildWith, a memo of all, 1000 logins | 39,846 | 26,490 | 0.65 | 0.65 to 0.66 | 25,428 | 0.65 |
| QuickStore.get, 1000 logins | 363 | 30.59 | 0.08 | 0.06 to 0.09 | 29.89 | 0.08 |
| QuickStore.find, 1000 logins | 351 | 27.08 | 0.07 | 0.06 to 0.08 | 27.90 | 0.08 |
| QuickStore.toBytes, 1000 logins | 573 | 268 | 0.47 | 0.45 to 0.51 | 263 | 0.46 |
| lock: QuickKeyMemo.clear, 1000 logins | 78.16 | 5.63 | 0.07 | 0.06 to 0.08 | 5.02 | 0.07 |
| Vault.unlock and the first reconcile, 10000 logins | 6,176,696 | 814,353 | 0.14 | 0.13 to 0.19 | 834,026 | 0.14 |
| reconcile again, nothing new, 10000 logins | 248,718 | 138,418 | 0.57 | 0.53 to 0.59 | 140,972 | 0.56 |
| lock: the end of a session that has read 10000 logins | 12,390 | 6,450 | 0.54 | 0.53 to 0.55 | 7,132 | 0.55 |
| VaultLog.fromBytes, 10000 logins | 23,247 | 15,955 | 0.67 | 0.65 to 0.71 | 14,061 | 0.67 |
| VaultLog.toBytes, 10000 logins | 33,660 | 19,934 | 0.59 | 0.58 to 0.6 | 20,450 | 0.61 |
| VaultLog.summary, 10000 logins | 4,136 | 1,679 | 0.42 | 0.41 to 0.44 | 1,729 | 0.42 |
| VaultLog.sketch, 10000 logins | 4,777 | 3,912 | 0.82 | 0.81 to 0.84 | 3,840 | 0.81 |
| VaultLog.fingerprint, 10000 logins | 1,578 | 936 | 0.60 | 0.59 to 0.6 | 928 | 0.59 |
| VaultLog.deltaPartsFor a new device, 10000 logins | 33,788 | 25,968 | 0.79 | 0.7 to 0.83 | 27,902 | 0.78 |
| VaultLog.apply to an empty log, 10000 logins | 231,913 | 66,738 | 0.28 | 0.27 to 0.31 | 63,697 | 0.28 |
| EntryIndex.init, 10000 logins | 46,423 | 30,077 | 0.69 | 0.65 to 0.76 | 31,722 | 0.64 |
| EntryIndex.view, by name, 10000 logins | 522 | 204 | 0.41 | 0.38 to 0.42 | 212 | 0.39 |
| EntryIndex.view, by date, 10000 logins | 400 | 204 | 0.51 | 0.5 to 0.54 | 219 | 0.53 |
| EntryIndex.view, a search, 10000 logins | 172 | 42.52 | 0.25 | 0.24 to 0.27 | 48.96 | 0.27 |
| EntryIndex.view, "a" typed, 10000 logins | 1,024 | 276 | 0.27 | 0.26 to 0.28 | 297 | 0.29 |
| EntryIndex.view, "mail" typed, 10000 logins | 714 | 263 | 0.37 | 0.35 to 0.39 | 265 | 0.37 |
| EntryIndex.view, "amber" typed, 10000 logins | 449 | 84.13 | 0.19 | 0.17 to 0.2 | 88.82 | 0.18 |
| lock: the end of an EntryIndex, 10000 logins | 3,291 | 255 | 0.08 | 0.07 to 0.08 | 251 | 0.07 |
| open one letter: a view and siteLabels of its 634 rows, 10000 logins | 735 | 384 | 0.55 | 0.52 to 0.55 | 384 | 0.53 |
| QuickStore.rebuildWith, no memo yet, 10000 logins | 427,014 | 429,342 | 0.98 | 0.84 to 0.99 | 405,449 | 0.99 |
| QuickStore.rebuildWith, a memo of all, 10000 logins | 424,111 | 305,002 | 0.70 | 0.69 to 0.72 | 287,804 | 0.71 |
| QuickStore.get, 10000 logins | 7,624 | 87.12 | 0.01 | 0.01 to 0.01 | 49.67 | 0.01 |
| QuickStore.find, 10000 logins | 6,879 | 72.65 | 0.01 | 0.01 to 0.01 | 41.13 | 0.01 |
| QuickStore.toBytes, 10000 logins | 11,501 | 7,836 | 0.63 | 0.57 to 0.65 | 6,413 | 0.59 |
| lock: QuickKeyMemo.clear, 10000 logins | 974 | 87.08 | 0.11 | 0.08 to 0.15 | 64.16 | 0.07 |
| a session of two devices, both sides | 3,003 | 1,829 | 0.61 | 0.6 to 0.63 | 1,837 | 0.61 |
| SecureSession.seal and open, 900 KB | 1,397 | 971 | 0.68 | 0.64 to 0.68 | 889 | 0.64 |
| an SSH signature by two devices: sign, cosign, finish | 1,915 | 955 | 0.50 | 0.5 to 0.5 | 952 | 0.50 |
| sealEmergencyKey | 111,827 | 120,399 | **1.07** | 0.99 to 1.11 | 123,806 | **1.11** |
| emergencyGalleryPicture, 1024 x 1024 | 297,480 | 235,232 | 0.79 | 0.78 to 0.79 | 234,194 | 0.78 |
| HiddenPicture.hide, 1024 x 1024 | 10,567,737 | 12,470,561 | **1.18** | 1.18 to 1.2 | 12,660,205 | **1.21** |
| EmergencyKey.fromPicture | 628,578 | 629,079 | 1.02 | 0.98 to 1.04 | 655,769 | **1.08** |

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
