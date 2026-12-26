# The Mac app on the Blood core: where it stands

**An experiment. Nothing ships, no cryptographer has read the code that joins the ports, and no Swift was ever compiled.** Linux x86-64 only. Rust `3f6bfc16`.

**Plan steps 0, 2 and 4 are done.** One Blood library of 184 exports (`mac/blood-ffi`) answers 167 of the app's 294 calls (`coverage.md`'s list): each compared with vulti-ffi on two seeds and two back ends, 0 wrong,
0 traps, and each caught when it is broken on purpose. Nothing here has run on a Mac.

| Group | Exports | Cases, two seeds, one back end | Broken copies | Report |
|---|---|---|---|---|
| slice: passwords, codes, health | 11 | 522,438 | 13 of 13 | `first-pass.md` |
| entries: labels, second factors, uses | 14 | 240,232 | 17 of 17 | `step2/entries.md` |
| files: sealing, sites, a backup's length | 16 | 565,000 | 25 of 25 | `step2/files.md` |
| items: typed items, ID scans, gallery | 14 | 452,193 | 20 of 20 | `step2/items.md` |
| folders: names of folders and files | 7 | 140,800 | 9 of 9 | `step2/folders.md` |
| imports: logins from a file, a new login | 11 | 248,835 | 17 of 17 | `step2/imports.md` |
| codes: authenticator exports, the CSV | 5 | 60,181 | 7 of 7 | `step2/codes.md` |
| key: the key share as an object | 13 | 129,477 | 14 of 14 | `step4/key.md` |
| ssh: signing by two devices, the agent's messages | 28 | 143,634 | 34 of 34 | `step4/ssh.md` |
| sessions: setup, reshare, a part of an unlock | 15 | 87,566 | 23 of 23 | `step4/sessions.md` |
| emergency: codes and pictures | 22 | 120,227 and 3,368 | 33 of 33 | `step4/emergency.md` |
| cosign: co-signers | 16 | 205,589 | 20 of 20 | `step4/cosign.md` |
| opening: a vault made, opened, restored | 10 | 50,155 | 20 of 20 | `step4/opening.md` |

The other two exports are `interfaceVersion` and `objectEnd`.

## Secrets
Objects are `std.hot` handles (decision 22): Swift has a number. `mac/blood-ffi/residue.sh` looks through the whole memory of the process for known secrets after each kind of call, each refusal and each end, on both back ends:
**nothing is left off the stack or on it once the objects are ended.** To run after every change: a new value can carry off what lies on the stack, and in one build a leak showed that another did not have.

**Open, for a cryptographer:** a trap while an object is lent leaves it in memory, unwiped, until the process ends. Each step 4 report says which calls lend what.

## The older ports
All at `3f6bfc16` and pushed: totp, psl, health, usage, login_page, password_import, list_model, code_import, item, csv, merge, picture, picture_gallery, picture_key (`older/`), and each wipe of the Rust's is there or listed.
- **On a Mac:** `harness-picture_key/vectors/picture_key.txt` is to be written again.
- **Listed, not changed,** as the files are copied into frozen packages: three wipes (`older/item.md`, `merge.md`, `picture_key.md`), the stale copies in `blood/vault` and `blood/sync` (`older/stale-copies.md`), and
  `KeyShare.release` of `blood/shares`, which leaves a copy of the signing root in freed memory (`step4/key.md`; worked round here).
- Speed (decision 13): being measured, no tuning.

## Swift
`mac/swift`: the typed calls, the bridge under the app's own names, objects, and `BloodKeys.swift`, the seven classes that hold key shares. **That last one cannot be switched on yet**: `Vault` and `UnlockedVault` take key shares too, and
Blood has 8 of the 23 methods of theirs that the app calls.

## Next
1. A Mac: compile it, `Tests/`, then `first-pass.md`'s list "Needs a Mac".
2. Step 3, sites and passkeys (needs nothing new), and step 5, quick access and vault names.
3. Step 6, the vault session with pairing, sync and the list. `reconcile` is some 450 lines that exist only in vulti-ffi. `EntryIndex` with its `Rows::of` belongs here too (`older/list_model.md`).
