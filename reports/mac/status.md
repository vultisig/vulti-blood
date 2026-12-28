# The Mac app on the Blood core: where it stands

**An experiment. Nothing ships, and no cryptographer has read the code that joins the ports.** All results here are of Linux x86-64; the Mac's are in `../handoff/mac/`. Rust `3f6bfc16`.

**The goal (decision 27): the first Mac build, the app's screens over Blood with no Rust core linked.** One Blood library (`mac/blood-ffi`) answers the calls; one generated Swift file
(`mac/swift/DropIn/vulti_ffi.swift`) takes the place of UniFFI's, so that no other Swift file changes. Each call is compared with vulti-ffi on two seeds and two back ends: 0 wrong, 0 traps, and caught when it is broken on purpose.


## On hold until 30 December 2026 (written 28 December)

Two branches, neither on main. Work goes on from them, in this order.

1. **`vulti-wip/proven-wipes`, `931f9e81`.** No wipe of the stack after `deviceId`, `epoch` and `newPqIdentitySeed`, whose machine code loads no secret; more freed texts wiped (the locked store's search words first); `residue_calls` with a process for each call and freed blocks held; `splitQr` with one copy; -3 is `notHeld` in Swift and Kotlin. It takes the place of `wear-calls` and `alone-calls`.
   - Ran on 0.0.22: 24 parts, two seeds, both back ends, 7,095,718 cases, 0 wrong; four parts again after the last change; the search of memory clean.
   - **Missing:** `mac/blood-ffi/loads.sh` over a library built by 0.0.25, x86-64 and arm64 (if it fails for a call, that call gets its wipe back), and the app's tests and gate (`push.sh`, `slow.sh`) on the merged tree. Both need vultisig/blood, which the library's session may not read. **For the owner: who runs them.**
2. **`vulti-wip/new-login`, `00f305d3`, on top of it.** `newLogin` about a quarter faster here (0.60 to 0.75 of the Rust, was 0.82); a Mac had 1.23 before and has not measured it.
   - **Not to land as it is:** its wipe is 3 KB in the place of 8 by the search alone. Either the call's deepest use of the stack is measured first, or `cover_some` goes back in `vb_mac_new_login`; the rest of the change does not depend on it.

Also open: `HiddenPicture.hide`, 1.08 to 1.10 on a Mac (`step7/picture-speed.patch`, with the ports' session); the whole speed table and all broken copies again on main as it is since `f8f9e39b`; Blood's pool takes 1 MB for each worker thread (a wish for the runtime).

## For the Mac session

**The app runs on it** (`../handoff/mac/first-build-attempt-2.md`, 329 exports): vault made, saved, locked, unlocked, a login added, the list, a second device paired, both in step; no trap, nothing wrong. 161 of its 221 features were not tried yet.
Its two mends are in: the fork's compiler refused `status_of` in `sharing.blood` (their patch), and one line of `Core.swift`. **`drop-in.sh` needs no patch any more.** UniFFI's file: `VULTI_FFI_SWIFT`, or its path to `generate.sh`.
A mend of the Swift goes into `mac/swift/App/`, not `DropIn/`; then run `generate.sh`. 25 calls of UniFFI's file that no app code makes are not there; one of them would stop the app and write its name to the log.

- **The fork** is taken as it is: `. fork/env.sh`, then the script (the caller's `PATH` comes first now, no `HOME` of its own is needed); it prints which Blood it uses. macOS 14.4 is set for the library and the app. All results here are of 0.0.22. Run first: `cc -I<out> mac/blood-ffi/test.c <out>/libvulti_blood.a -o t`, with cases made on Linux or by
  `mac/differential` (Rust, offline: `cargo build --release --locked`); it prints counts only.
- **`VULTI_RUST=YES` matters for all three measurements:** in Release it is NO, and the app then answers sites, the list and imports with Swift code of its own. The size baseline was taken with NO.
- **The app's own identity** (`handoff/mac/APP-IDENTITY.md`) is the private branch's: the script changes none of it, and ends with the lines that still name the real app. While there are any, do not launch.
- **iroh is out (decision 58):** `mac/swift/drop-in.sh <checkout>` takes it out of the Swift route's checkout; `--keep-iroh` and `mac/iroh-shim` are gone (last at `4d9777ce`). What a person loses: `../net/without-iroh.md`. The script was not run since.
- **Not built:** Intel, iPhone, Watch. The other Mac targets that link the core (`VultiMacAutoFill`, `VultiHarness`) use the same two files.
- **Python 3.11** or later for `bindgen/vbgen`.
- Swift links the library statically: it needs no other library of Blood's. Runtime names have the prefix `vulti_blood_`.
- **On trouble:** `log stream --predicate 'subsystem == "vulti.blood"'` shows the names of calls that failed. A trap in a call that the Rust cannot refuse ends the app, as a panic does with UniFFI.

## The 294 calls
Two counts: UniFFI's file has **333** calls, and `binding.py` counts those: **309** are Blood's. The app's code makes **294** of them (`coverage.md`), and the table counts these: all are Blood's. The other 15 that are answered came along; the 24 that are not, nobody calls.

<!-- calls -->
**294 of 294 done, 0 in progress, none not started.**

| Feature | | Done | In progress |
|---|---|---|---|
| Unlock | 10 of 10 | KeyShare: fromBytes, deviceId, epoch, members, partialUnlock, publicShares, toBytes, vaultPublicKey; Vault: unlock, unlockChallenge | - |
| Vault session, decoy, activity | 23 of 23 | ActivityBox: init, fromBytes, record, toBytes; UnlockedVault: addActivity, createDecoy, keepDecoyActivity, mirror, openActivityBox, openDecoy, reconcile, resolve, sealEntry, setActivityDecoy; Vault: fromBytes, sealEntry, toBytes; activityBoxSize, activityEvent, activityLine, activityMaxShown, createVaultUnlocked, decoyEntry | - |
| List model | 8 of 8 | EntryIndex: init, factors, passkeys, pick, site, view; entryIndex, titleLetter | - |
| Items and edits | 28 of 28 | cleanAltHosts, cleanLabel, entryUsage, idFromBarcode, idFromPrintedText, idFromText, itemKinds, itemPhotoLabel, itemPhotos, itemSearchText, itemTitle, itemWithPhotos, labelMenu, loginLabelName, loginLabels, normalizeLoginUrl, openSiteUrl, pendingPassword, recentEntry, secondFactorLabel, secondFactorMethods, usageLine, usesEntry, wifiFromQr, wifiQr, withNoteLine, withPasswordHistory, newLogin | - |
| Import, export, backup | 16 of 16 | LoginImport: counts, listed, toSave, wipe; UnlockedVault: backupHeader, openBackup; backupHeaderLength, backupPreambleLength, isCodeTransfer, loginsCsv, parseCodeExport, parseCodeTransfer, planCodeImport, importNotIn, planImportRows, planPasswordImport | - |
| Password generator | 3 of 3 | defaultPasswordStyle, generatePassword, passwordStrength | - |
| Password health | 3 of 3 | breachPrefixes, changePasswordUrl, passwordHealth | - |
| One-time codes | 6 of 6 | UnlockedVault: codePieces; parseOtpauth, totpCode, totpFixedValue, totpFromSecret, totpJoin | - |
| Passkeys | 6 of 6 | QuickStore: passkeys; passkeyAssert, passkeyCreate, passkeyFolds, passkeyIdentities, passkeyRegister | - |
| Pairing and sync | 40 of 40 | SecureSession: open, peerIdentity, seal; SessionInitiator: init, finish, qr; SessionResponder: init, complete, response; VaultLog: init, fromBytes, add, apply, count, deltaFor, deltaPartsFor, deltaPartsForSketch, fingerprint, sketch, summary, toBytes, version; deltaChanges, deviceEntry, newPqIdentitySeed, openDevicePackage, openUnsyncedNote, ownIdentity, packDelta, packSummary, qrLink, qrWithTailcat, qrWithVault, readOffer, sealDevicePackage, sealUnsyncedNote, sketchFingerprint, splitQr, unpackSync, unseenDevices | - |
| Sharing | 18 of 18 | UnlockedVault: acceptedIdOf, memberSaveAllowed; acceptedEntryId, acceptedSaveId, memberShare, openSharePackage, sealSharePackage, setMemberShare, shareKinds, shareMemberSaves, shareOwnChoice, shareStatusEntry, shareableKinds, sharedBlobs, sharedDigest, sharedEntry, sharedLogins, sharedIds | - |
| Co-signers | 13 of 13 | UnlockedVault: cosignProof, cosignProofOk, cosignerPieces; cosignUnlock, cosignerFirstId, cosignerLastId, enrollCosigner, enrollPart, newEnrollSeed, nextCosignerId, openEnrollPart, sealEnrollPart, shareWithCosigner | - |
| Emergency key | 23 of 23 | EmergencyKey: open, epoch, isHidden, isKeyOf, shareFor; HiddenPicture: init, decoy, fromBytes, bytes, seal; KeyShare: hasEmergencyKey, withSealedKey; decoyEmergencyCode, decoyEmergencyKey, emergencyDecoySealed, emergencyDeviceId, emergencyMembers, isEmergencyKey, minPassphraseLength, restoreUnlock, sealEmergencyCode, sealEmergencyKey, spareKeyId | - |
| SSH | 23 of 23 | KeyShare: hasSigningRoot, sshNewKey, sshSealedShare; SshShare: cosign, deviceId, sign; SshSignSession: commitment, finish; sshAgentBodyLength, sshAgentFailure, sshAgentIdentities, sshAgentRequest, sshAgentSignature, sshAuthorizedKey, sshDescribe, sshDeviceKey, sshDeviceSignature, sshFingerprint, sshKeyBlob, sshKeyIdField, sshOpenShare, sshSignerField, sshSignerTwo | - |
| Quick access (locked) | 18 of 18 | QuickKeyMemo: init, open, clear, count, seal; QuickStore: init, fromBytes, rebuild, rebuildRanked, rebuildWith, find, findWithFiles, get, toBytes, upsert, upsertEdit; changedSince, quickFindInEntriesRanked | - |
| Sites | 7 of 7 | normalizeHost, siteClean, siteLabels, siteLookup, siteOfLogin, siteToStore, siteWithoutWww | - |
| Pictures | 5 of 5 | EmergencyKey: fromPicture; HiddenPicture: hide; emergencyGalleryCount, emergencyGalleryPicture, emergencyGalleryStyle | - |
| Files | 18 of 18 | EntryIndex: countIn, filesFound, filesIn, folders, moved; fileBlobId, folderPath, isFileBlobId, maxBlobSize, maxFileSize, openFile, sealFile, fileSize, fileType, folderMoved, folderNamed, foldersInOrder, foldersInside | - |
| Agent tools: ask-first grants | 4 of 4 | grantItem, memberLogins, runningGrants, sealLoginGrant | - |
| Setup, reshare, add device | 15 of 15 | KeyShare: isOneDevice; ReshareSession: init, dealing, shareFor; SetupSession: init, oneDevice, twoDevices, dealing, finalize, members, shareFor; addDeviceFinalize, emergencyFinalize, newKeysFinalize, reshareFinalize | - |
| Vault names and slots | 7 of 7 | VaultSlot: decoy, derive, open, seal, tag; decoyVaultSlot, normalizeVaultName | - |
<!-- end -->

## Proof, by group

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
| pairing: QR, sessions of two devices, packages | 26 | 83,559 | 36 of 36 | `step6/pairing.md` |
| slots, passkeys, quick: the locked store, names | 41 | 142,090 | 60 of 60 | `step6/quick.md` |
| sharing and grants | 23 | 134,219 | 67 of 67 | `step6/sharing.md` |
| list: `EntryIndex` | 13 | 407,987 and 97,836 | 43 of 43 | `step6/list.md` |
| activity, the decoy vault, backups | 18 | 33,694 | 32 of 32 | `step6/activity.md` |
| log: the vault's log, what a sync sends | 20 | 83,152 | 28 of 28 | `step6/log.md` |
| reconcile: reconcile, resolve, mirror, seal | 4 | 43,935 | 30 of 30 | `step6/log.md` |

The other two exports are `interfaceVersion` and `objectEnd`.

**The whole again on one library of all exports, at `19439e48`** (the ports with `twin()` and `own()`, `df054160`; own back end sha256 `5ed0702c036c695b`, clang `e82e52c123138a0a`): 24 parts, two seeds, both back ends: 7,109,670 cases, 1,409,898 damaged arguments, 0 wrong, 0 traps. The memory search over it: nothing left behind, both back ends, a short password that 150 logins have included.
Seed 7 of `reconcile` gave 1 wrong `sealEntry` on that library: two versions of an entry with one date, where the Rust takes whichever its hash map gives last. The case program leaves such out, but forgot them from round to round; mended, seeds 1 to 8 give 0 wrong (own; 1, 2 and 7 on clang too). All 233 broken copies are caught.

**Beside another thread** five calls could do their work and then say that it was not done, or give a made-up number; a caller without Swift's locks lost saves by it. Mended, with a test of two threads: `step7/busy.md`.

## Secrets
Objects are `std.hot` handles (decision 22): Swift has a number. `mac/blood-ffi/residue.sh` looks through the whole memory of the process for known secrets after each kind of call, each refusal and each end, on both back ends:
**nothing is left off the stack or on it once the objects are ended.** To run after every change: a new value can carry off what lies on the stack, and in one build a leak showed that another did not have.

**The search was blind to part of it, and is mended.** The allocator writes over the first 16 bytes of a block that is freed, and many patterns lay in those: with the wiping of entries taken out, the list's search found 1 of 10 texts, now all 10. Every value of 32 bytes or more has a pattern of its last 16 bytes now. What came to light:
- **Mended:** a passphrase refused because it is the vault's name was left in freed memory, as the name (`emergency.blood`; emergency's cases again, three seeds, both back ends: 361,246, 0 wrong).
- **Names, no secrets, mended in part:** an entry is wiped whole now when this library is done with it, sites, usernames and labels too, as the Rust's `Entry::zeroize` (`mac.wire.wipe`; before, only passwords, notes, keys, items). An item's kind, title, folder and field names lie in blocks of their own. All 24 parts on it, two seeds, both back ends: 7,110,076 cases, 0 wrong; no secret left in memory.
  **Short names too:** sites, usernames, labels, a file's label, name and folder, a code's issuer and account, a passkey's names, the second factor's address, page and other sites are read into blocks of their own, as secrets are (`In.secret`), so a list that grows leaves none behind. Not ids, types, hashes and field names: they tell nothing of a person.
  With one name of 16 letters in 150 logins, copies left in freed memory after a call (`residue_short`, second half, which counts and fails nothing): before 349 to 703, now 0 for `loginsCsv` and `changedSince`, 5 for an index, 56 and 86 for the quick store's rebuild and find. All that is left are files' names and labels, no username: `blood/quick` makes rows and keys of them and does not wipe those, nor does the Rust (`NamedCred`: username, password, notes, code, card, item, the file's key). The `names` mend of `blood/` (`da5ac500`) is in and changes none of these numbers. The same 24 parts again on it: 7,112,236 cases, 0 wrong; no row slower that could be told from the noise.
  Still there: ids, sites, folders and second factors' addresses from a site's labels and from answers about the list, where the Rust leaves copies too; sites and names of the activity log.
- **Not seen by any search:** a secret of 16 bytes alone in a freed block, and what is left of one of 17 to 31.

**Short passwords after a lock: mended.** Texts of up to 23 bytes were left in freed memory by lists that grew; each secret text has a block of its own now (`../crypto/short-texts.md`), here too.

**Open, for a cryptographer:** a trap while an object is lent leaves it in memory, unwiped, until the process ends. Each step 4 report says which calls lend what.

## The older ports
All at `3f6bfc16` and pushed: totp, psl, health, usage, login_page, password_import, list_model, code_import, item, csv, merge, picture, picture_gallery, picture_key (`older/`), and each wipe of the Rust's is there or listed.
- **Listed, not changed,** as the files are copied into frozen packages: three wipes (`older/item.md`, `merge.md`, `picture_key.md`), the stale copies in `blood/vault` and `blood/sync` (`older/stale-copies.md`), and
  `KeyShare.release` of `blood/shares`, which leaves a copy of the signing root in freed memory (`step4/key.md`; worked round here).
- Speed (decision 13): `speed.md`, 86 rows timed again at `b254c9b7` after a fault of `speed.sh` (it could time an older library). The first reconcile at 10,000 logins: 0.14 of the Rust's time. Memory and size: `memory-size.md`.
- The Blood app calls these functions as Blood: `mac/blood-ffi/app-check.sh` before each push names the app's calls that a change breaks. `b254c9b7` was pushed without it and broke two.

## On the Mac (`../handoff/mac/blood-core-mac.md`, arm64, the first 184 exports)
5,938,146 cases, 0 wrong, both back ends; every broken copy caught; nothing left in memory; Blood's Swift beside the Rust's: 455 checks right. Its two edits for macOS and its stale lines of `broken/` are taken over here. The other 145 exports were not compared there yet; the app uses many of them (attempt 2).

## In work
`quick`'s rebuild patch is on main (`43403077`, `../crypto/quick-rebuild.md`): `quick`'s 44 broken copies all caught there, the four new ones too. Waiting: `step7/picture-speed.patch` (`blood/picture_key`), reviewed, for the 0.0.23 session to put on main; then all again.
