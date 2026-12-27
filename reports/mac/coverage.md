# Which of those calls Blood can answer

vultisig/vulti `3f6bfc16` against `blood/` at `14dbf4c`, 2026-12-26. **By reading both sources**; for what was compared by running, see
each module's report. That a call is "covered" says an export does the work, not that the app could use it as it is.

**Read this first**

- **No call in the table keeps an object.** Every export takes its state as bytes and gives it back. That is a design question of its own
  (`interface-design.md`), so it is not counted against a call here.
- **The Public Suffix List is in no Blood file.** The ports ask the host for it. Without the Rust, something else has to hold it.
- **Six ports are behind the Rust at this commit.** Their harnesses compare them with commits from before `align-core`.
  - *Shown by running* (`first-pass.md`): `totp` takes a Steam link the Rust refuses; `health` words a time, reads use records and judges a
    host by older rules.
  - *By reading*: `password_import` has the old site rule: from `bank.com/?next=https://evil.com` it takes `evil.com`, the Rust
    `bank.com`. `list_model` files a title that starts with a line break under `#`, the Rust under its letter, and says `FILE` for a file
    with no type where the Rust gives no text. `login_page` and `code_import` find a login's site by the older rule.
- **Agent tools** (`agent_tools.rs`) are not in `align-core`. Only the ask-first grants are.
- **tailcat** is not in vulti-ffi; Blood's is `blood/net`. **iroh** (`vulti-net`) is not in vulti-ffi either and is not in the Blood apps (`reports/net/without-iroh.md`).

**Status.** *Covered*: one export does it; converting records is allowed. *Export missing*: all the logic is in Blood, no single export
does it. *Logic missing*: some of it is in no Blood file. *Glue*: no logic. The worst that applies counts.

## Totals

| Status | Callables |  |
|---|---|---|
| **Covered** | 139 |  |
| with an export made as an interface (`vb_*`) | 62 |  |
| with an export made for a test harness | 77 | takes keys or a whole session as bytes, random bytes as input |
| **Export missing** | 52 | the logic is in Blood, in pieces or inside |
| **Logic missing** | 46 | in vulti-ffi alone 40, in vulti-core 7 (one is in both) |
| **Only glue** | 57 | a field, a constant, or reading and writing its own object |
| **All** | 294 |  |

12 calls need the Public Suffix List, by their notes: `EntryIndex.passkeys`, `cleanAltHosts`, `normalizeHost`, `passkeyFolds`, `planCodeImport`, `quickFindInEntriesRanked`, `importNotIn`, `siteLabels`, `siteLookup`, `siteOfLogin`, `siteToStore`, `siteWithoutWww`.

## By feature

| Feature | All | Covered | Covered, harness export | Export missing | Logic missing | Glue |
|---|---|---|---|---|---|---|
| Unlock | 10 |  | 1 | 3 |  | 6 |
| Vault session, decoy, activity | 23 |  | 7 | 9 | 3 | 4 |
| List model | 8 | 1 | 1 | 1 | 4 | 1 |
| Items and edits | 28 | 15 | 5 |  | 6 | 2 |
| Import, export, backup | 16 | 4 | 1 | 5 | 2 | 4 |
| Password generator | 3 | 2 |  |  |  | 1 |
| Password health | 3 | 3 |  |  |  |  |
| One-time codes | 6 | 5 | 1 |  |  |  |
| Passkeys | 6 |  | 6 |  |  |  |
| Pairing and sync | 40 | 6 | 14 | 10 | 3 | 7 |
| Sharing | 18 |  | 2 | 1 | 14 | 1 |
| Co-signers | 13 |  | 9 | 1 | 1 | 2 |
| Emergency key | 23 |  | 9 | 1 | 4 | 9 |
| SSH | 23 | 2 | 10 | 5 |  | 6 |
| Quick access (locked) | 18 | 1 | 4 | 2 | 5 | 6 |
| Sites | 7 |  | 7 |  |  |  |
| Pictures | 5 | 4 |  |  |  | 1 |
| Files | 18 | 13 |  | 3 |  | 2 |
| Agent tools: ask-first grants | 4 |  |  |  | 4 |  |
| Setup, reshare, add device | 15 |  |  | 11 |  | 4 |
| Vault names and slots | 7 | 6 |  |  |  | 1 |
| **All** | 294 | 62 | 77 | 52 | 46 | 57 |

### Unlock

| Call | Status | In Blood | Note |
|---|---|---|---|
| `KeyShare.fromBytes` | glue | shares: vsh_json op 3 (shares/seam.blood:219) | serde of v3 wrapper; Blood reads the inner key share JSON |
| `KeyShare.deviceId` | glue | - | field |
| `KeyShare.epoch` | glue | - | field |
| `KeyShare.members` | glue | - | field: keys of the verification shares |
| `KeyShare.partialUnlock` | export missing | unlock: vun_partial (unlock/seam.blood:74); shares: KeyShare.pq_scalar (shares/sharing_p384.blood:205) | rng; export gives the P-384 partial only, k share must be added beside it |
| `KeyShare.publicShares` | glue | shares: PublicShares.to_json (shares/sharing_p384.blood:529) | serde of v3 and sign wrapper; the answer is public |
| `KeyShare.toBytes` | glue | shares: vsh_json op 3 (shares/seam.blood:219) | serde of v3 wrapper; dealt_k is left out |
| `KeyShare.vaultPublicKey` | export missing | shares: encode (shares/p384_point.blood:346); shares: PublicShares.from_json (shares/sharing_p384.blood:639) | field as uncompressed SEC1; no export gives it from a share; the answer is public |
| `Vault.unlock` | export missing | vault: VaultPublic.unlock (vault/public.blood:180) | vv_call op 21 unlocks but returns only a proof and a decoy, never the session or its secret |
| `Vault.unlockChallenge` | covered-harness | vault: vv_call op 11 (vault/seam.blood:364) | op gives the compressed point (49 bytes), ffi the uncompressed one (97) |

### Vault session, decoy, activity

| Call | Status | In Blood | Note |
|---|---|---|---|
| `ActivityBox.init` | export missing | actlog: ActivityBox.assemble (actlog/activity.blood:566); seal3: vs3_random, vs3_seal | rng; two random keys and 256 filler seals are the caller's |
| `ActivityBox.fromBytes` | covered-harness | actlog: va_call op 11 (actlog/seam.blood:394) | fixed layout, size and magic checked |
| `ActivityBox.record` | export missing | actlog: record_plan, push_cell (actlog/activity.blood:614, :635); seal3: vs3_seal | rng; the two seals and the vault's entry key are the caller's |
| `ActivityBox.toBytes` | covered-harness | actlog: va_call op 11 (actlog/seam.blood:394) | - |
| `UnlockedVault.addActivity` | export missing | actlog: add_plan (actlog/activity.blood:896); sync: reconcile, VaultLog.add; vault: UnlockedVault.seal_entry | rng; three packages to compose; memo of activity records held in the ffi session |
| `UnlockedVault.createDecoy` | covered-harness | vault: vv_call op 36 (vault/seam.blood:364) | rng |
| `UnlockedVault.keepDecoyActivity` | export missing | actlog: keep_decoy_plan (actlog/activity.blood:992); sync: reconcile (sync/reconcile.blood:265); vault: open_decoy, seal_entry | rng; changes both logs; reconciles, seals and log adds are the caller's |
| `UnlockedVault.mirror` | logic missing | sync: reconcile_copies (sync/reconcile.blood:282); vault: UnlockedVault.seal_entry (vault/session.blood:198); behind: written_over | ffi: ~120 lines, the diff and repair passes; rng. OWNER: "same" ignores totp and passkey, so a change of those alone never reaches the decoy |
| `UnlockedVault.openActivityBox` | export missing | actlog: opened (actlog/activity.blood:718); vault: UnlockedVault.open_sealed (vault/session.blood:360) | two packages; the short loop over the box's cells is the caller's |
| `UnlockedVault.openDecoy` | export missing | vault: UnlockedVault.open_decoy (vault/session.blood:184) | vv_call op 37 opens it but returns only a proof, not the session |
| `UnlockedVault.reconcile` | logic missing | sync: reconcile_merging (sync/reconcile.blood:273); behind: of_entries (behind/lib.blood:166); actlog: events_of (actlog/activity.blood:862) | ffi: ~450 lines: merge of the sharing record (SharedNote), decoy, recent, usage, status; rng; memos and list held in session |
| `UnlockedVault.resolve` | covered-harness | sync: vy_call op 33-35 (sync/seam.blood:358) | rng; gives the whole new log |
| `UnlockedVault.sealEntry` | export missing | vault: vv_call op 32 (vault/seam.blood:364); behind: vb_behind_written_over (behind/seam.blood:36) | rng; device records first moved past the time held in the ffi session's memo |
| `UnlockedVault.setActivityDecoy` | export missing | actlog: set_decoy_with (actlog/activity.blood:674), logins_of (:1059); vault: open_decoy, derived_key (vault/session.blood:184, :437) | vv_call and va_call to compose |
| `Vault.fromBytes` | glue | vault: VaultPublic.parse (vault/public.blood:29) | serde; vv_call op 10 does the round trip |
| `Vault.sealEntry` | covered-harness | vault: vv_call op 13 (vault/seam.blood:364) | rng |
| `Vault.toBytes` | glue | vault: VaultPublic.write_json (vault/public.blood:38) | serde; vv_call op 10 does the round trip |
| `activityBoxSize` | glue | actlog: BOX_SIZE (actlog/activity.blood:56) | constant |
| `activityEvent` | covered-harness | actlog: va_call op 1 (actlog/seam.blood:394) | rng (8 bytes) |
| `activityLine` | covered-harness | actlog: va_call op 2 (actlog/seam.blood:394) | - |
| `activityMaxShown` | glue | actlog: MAX_SHOWN (actlog/activity.blood:64) | constant 100 |
| `createVaultUnlocked` | export missing | vault: VaultPublic.create (vault/public.blood:98) | rng; vv_call op 20 gives the vault but not the session or its secret; needs dealt k from the share handle |
| `decoyEntry` | logic missing | - | ffi: ~30 lines, the decoy record's JSON format (vault as hex, ids, retired) |

### List model

| Call | Status | In Blood | Note |
|---|---|---|---|
| `EntryIndex.init` | logic missing | list_model: Entry.named (list_model/list_model.blood:77) | core: words rule for untitled items, about 10 lines; Blood keeps no index, every call rereads the vault frame |
| `EntryIndex.factors` | logic missing | list_model: factors (list_model/list_model.blood:353) | core: count per way, within a pick, and leaving out folded passkeys, about 20 lines |
| `EntryIndex.passkeys` | covered-harness | passkey: vpk_folds (passkey/seam.blood:266) | gives entry ids, not row numbers; caller supplies the public-suffix answers |
| `EntryIndex.pick` | glue | - | ids to a row set; vb_list_model_view takes the ids themselves |
| `EntryIndex.site` | export missing | list_model: vb_list_model_site (list_model/seam.blood:80); passkey: vpk_folds (passkey/seam.blood:266) | Blood lists passkeys that Rust hides with their login; filter by vpk_folds first |
| `EntryIndex.view` | logic missing | list_model: vb_list_model_view (list_model/seam.blood:17) | core: segments (pill), hiding folded passkeys, counts and held per kind, forced kind All, about 45 lines |
| `entryIndex` | logic missing | list_model: Entry.named (list_model/list_model.blood:77) | ffi: numbered registry of open lists, emptied at lock, about 70 lines; core: kept index and words rule |
| `titleLetter` | covered | list_model: vb_list_model_text (list_model/seam.blood:131) | a title that starts with a line break: Blood gives #, Rust skips it |

### Items and edits

| Call | Status | In Blood | Note |
|---|---|---|---|
| `cleanAltHosts` | covered-harness | vault: vv_call op 1 (vault/seam.blood:364); vault: clean_alt_hosts (vault/sites.blood:216) | Public Suffix List by callback, not in Blood |
| `cleanLabel` | covered-harness | vault: vv_call op 3 (vault/seam.blood:364); vault: clean_label (vault/labels.blood:76) | - |
| `entryUsage` | covered | usage: vb_usage_entry (usage/seam.blood:21) | - |
| `idFromBarcode` | covered | idscan: vb_idscan_aamva (idscan/seam.blood:20) | - |
| `idFromPrintedText` | covered | idscan: vb_idscan_printed (idscan/seam.blood:29) | - |
| `idFromText` | covered | idscan: vb_idscan_mrz (idscan/seam.blood:12) | time is an input in Blood; Rust reads the clock |
| `itemKinds` | covered | item: vb_item_kinds (item/seam.blood:11) | constant table |
| `itemPhotoLabel` | covered | item: vb_item_photo_label (item/seam.blood:92) | - |
| `itemPhotos` | covered | item: vb_item_photos (item/seam.blood:67) | - |
| `itemSearchText` | covered | item: vb_item_search_text (item/seam.blood:113) | - |
| `itemTitle` | covered | item: vb_item_display_title (item/seam.blood:99) | - |
| `itemWithPhotos` | covered | item: vb_item_with_photos (item/seam.blood:76) | ffi conversion also cleans the folder and drops empty fields |
| `labelMenu` | covered-harness | vault: vv_call op 4 (vault/seam.blood:364); vault: label_menu (vault/labels.blood:126) | - |
| `loginLabelName` | logic missing | vault: LABELS (vault/labels.blood:23); vault: LABEL_NAMES (vault/labels.blood:29) | ffi: lookup and the words No label, about 7 lines; the tables are in Blood |
| `loginLabels` | glue | vault: LABELS (vault/labels.blood:23) | constant list |
| `normalizeLoginUrl` | covered | login_page: vb_login_page_normalize (login_page/seam.blood:11) | a typed address may carry credentials, which are dropped |
| `openSiteUrl` | covered | login_page: vb_login_page_open (login_page/seam.blood:21) | - |
| `pendingPassword` | logic missing | - | ffi: ~20 lines, compares a held save with the password history |
| `recentEntry` | logic missing | - | ffi: ~20 lines: sort, dedupe, newest 500, record format |
| `secondFactorLabel` | logic missing | - | ffi: method to words table, about 10 lines |
| `secondFactorMethods` | glue | vault: SECOND_FACTOR_METHODS (vault/labels.blood:15) | constant list |
| `usageLine` | logic missing | - | ffi: ~22 lines, the text "Used 23 times · mostly on ..." |
| `usesEntry` | covered | usage: vb_usage_add (usage/seam.blood:15) | caller picks the device's own record and wraps the notes as entry vulti-uses-<id> (ffi, ~8 lines) |
| `wifiFromQr` | covered | item: vb_item_from_wifi_qr (item/seam.blood:129) | - |
| `wifiQr` | covered | item: vb_item_wifi_qr (item/seam.blood:120) | the QR text holds the Wi-Fi password |
| `withNoteLine` | covered-harness | vault: vv_call op 2 (vault/seam.blood:364) | - |
| `withPasswordHistory` | covered-harness | vault: vv_call op 5 (vault/seam.blood:364); vault: carry_password_history (vault/labels.blood:159) | - |
| `newLogin` | logic missing | sites: to_store (sites/sites.blood:226); login_page: vb_login_page_normalize (login_page/seam.blood:11) | core: new_id and NewLogin::entry, about 20 lines; rng |

### Import, export, backup

| Call | Status | In Blood | Note |
|---|---|---|---|
| `LoginImport.counts` | glue | - | stored field; vb_password_import_plan returns the counts |
| `LoginImport.listed` | glue | - | host and username of the first entries held |
| `LoginImport.toSave` | export missing | password_import: vb_password_import_not_in (password_import/seam.blood:81); totp: vb_totp_from_secret (totp/seam.blood:38); sites: site_of_login (sites/rules.blood:206) | as importNotIn, then copies the entries held |
| `LoginImport.wipe` | glue | - | drops the held entries, which wipes them |
| `UnlockedVault.backupHeader` | export missing | actlog: header_parts, frame (actlog/backup.blood:377,399); vault: UnlockedVault.seal_authored (vault/session.blood:408) | va_call 24, vv_call 43 and 44, va_call 25; rng |
| `UnlockedVault.openBackup` | export missing | actlog: parts, read_header (actlog/backup.blood:322,415); vault: UnlockedVault.open_authored (vault/session.blood:414) | va_call 22, vv_call 43 and 45, va_call 26; gives a VaultLog handle |
| `backupHeaderLength` | covered-harness | actlog: va_call op 20 (actlog/seam.blood:394) |  |
| `backupPreambleLength` | glue | actlog: PREAMBLE_LEN (actlog/backup.blood:25) | constant 16 |
| `isCodeTransfer` | export missing | code_import: MIGRATION (code_import/code_import.blood:340); code_import: starts_with_in_any_case (code_import/code_import.blood:344); code_import: parse_migration (code_import/code_import.blood:355) | the prefix test exists only inside the parser; the scanned text holds OTP secrets |
| `loginsCsv` | covered | csv: vb_csv_logins_csv (csv/seam.blood:15) | OWNER: vault::Entry has no Drop, so the converted plaintext entries are freed unwiped |
| `parseCodeExport` | covered | code_import: vb_code_import_export (code_import/seam.blood:21) | - |
| `parseCodeTransfer` | covered | code_import: vb_code_import_migration (code_import/seam.blood:12) | - |
| `planCodeImport` | covered | code_import: vb_code_import_plan (code_import/seam.blood:27) | normalised hosts (Public Suffix List) are an input the caller must compute; the list is not in Blood |
| `importNotIn` | export missing | password_import: vb_password_import_not_in (password_import/seam.blood:81); totp: vb_totp_from_secret (totp/seam.blood:38); sites: site_of_login (sites/rules.blood:206) | caller must leave out files and deleted entries, and supply site roots and setup keys in one form |
| `planImportRows` | logic missing | password_import: ask, plan (password_import/password_import.blood:411,428) | core: id and entry assembly, about 20 lines; Blood clean_site and without_www differ from core sites; rng |
| `planPasswordImport` | logic missing | password_import: read, ask, plan (password_import/password_import.blood:262,411,428) | core: id and entry assembly, about 20 lines. Blood clean_site is the old rule: bank.com/?next=https://evil.com gives evil.com. rng |

### Password generator

| Call | Status | In Blood | Note |
|---|---|---|---|
| `defaultPasswordStyle` | glue | genpass: PasswordStyle (genpass/genpass.blood:59) | constant: 3 words, digits, special; Blood has the same as field defaults, no export |
| `generatePassword` | covered | genpass: vb_genpass_generate_password_system (genpass/seam.blood:46); genpass: vb_genpass_generate_password (genpass/seam.blood:25) | rng: system's own, or bytes given |
| `passwordStrength` | covered | genpass: vb_genpass_strength_line (genpass/seam.blood:89) | - |

### Password health

| Call | Status | In Blood | Note |
|---|---|---|---|
| `breachPrefixes` | covered | health: vb_health_breach_prefixes (health/seam.blood:31) | gives the first five hex of each password's SHA-1, meant to be sent out |
| `changePasswordUrl` | covered | health: vb_health_change_password_url (health/seam.blood:65) | RUN: gives a link for a host ending in a number past 32 bits, where the Rust gives none (first-pass.md) |
| `passwordHealth` | covered | health: vb_health_analyze_with_usage (health/seam.blood:53) | RUN: says "60 seconds" where the Rust says "1 minute"; its own reader of use records is an older one (first-pass.md) |

### One-time codes

| Call | Status | In Blood | Note |
|---|---|---|---|
| `UnlockedVault.codePieces` | covered-harness | vault: vv_call op 34 (vault/seam.blood:364) | session remade from its secret at each call |
| `parseOtpauth` | covered | totp: vb_totp_parse_otpauth (totp/seam.blood:31) | RUN: takes a Steam link (encoder=steam) that the Rust refuses (first-pass.md) |
| `totpCode` | covered | totp: vb_totp_code_at (totp/seam.blood:11) | time as input; answer lacks period, which the caller has (0 means 30) |
| `totpFixedValue` | covered | totp: vb_totp_fixed_value (totp/seam.blood:47) | - |
| `totpFromSecret` | covered | totp: vb_totp_from_secret (totp/seam.blood:38) | - |
| `totpJoin` | covered | totp: vb_totp_join (totp/seam.blood:79) | - |

### Passkeys

| Call | Status | In Blood | Note |
|---|---|---|---|
| `QuickStore.passkeys` | covered-harness | quick: vq_call op 7 (quick/seam.blood:405) | callback |
| `passkeyAssert` | covered-harness | passkey: vpk_assert (passkey/seam.blood:146) | - |
| `passkeyCreate` | covered-harness | passkey: vpk_create (passkey/seam.blood:66) | rng |
| `passkeyFolds` | covered-harness | passkey: vpk_folds (passkey/seam.blood:266) | Public Suffix List answers are an input; the list is not in Blood |
| `passkeyIdentities` | covered-harness | passkey: vpk_identities (passkey/seam.blood:233) | answer holds no secret; the entries given do |
| `passkeyRegister` | covered-harness | passkey: vpk_register (passkey/seam.blood:126) | - |

### Pairing and sync

| Call | Status | In Blood | Note |
|---|---|---|---|
| `SecureSession.open` | covered-harness | pairing: vpr_session op 1 (pairing/seam.blood:219) | session crosses as plain bytes; counter moves on |
| `SecureSession.peerIdentity` | glue | - | stored field; key form made in wrap by identity_bytes |
| `SecureSession.seal` | covered-harness | pairing: vpr_session op 0 (pairing/seam.blood:219) | session crosses as plain bytes; counter moves on |
| `SessionInitiator.init` | export missing | pairing: Initiator.new (pairing/pairing.blood:649) | callback, rng; vpr_new takes software key bytes, no hardware identity; QR text is vpr_offer op 3 |
| `SessionInitiator.finish` | export missing | pairing: Initiator.finish (pairing/pairing.blood:666) | callback, rng; uses up the initiator; vpr_finish takes software key bytes; pins are 1985 bytes there, ffi 2017 |
| `SessionInitiator.qr` | glue | - | returns the stored text, which carries the offer secret |
| `SessionResponder.init` | export missing | pairing: Offer.from_qr (pairing/pairing.blood:424), Responder.respond (pairing/pairing.blood:768) | callback, rng; vpr_respond takes offer bytes and software key bytes; pins are 1985 bytes there, ffi 2017 |
| `SessionResponder.complete` | covered-harness | pairing: vpr_complete (pairing/seam.blood:208) | uses up the responder; its state crosses as plain bytes |
| `SessionResponder.response` | glue | - | returns the stored message |
| `VaultLog.init` | glue | - | empty log |
| `VaultLog.fromBytes` | glue | sync: VaultLog.parse (sync/log.blood:251) | serde; vy_call op 1 does the round trip |
| `VaultLog.add` | covered-harness | sync: vy_call op 4 (sync/seam.blood:358) | whole log crosses as JSON in and out |
| `VaultLog.apply` | covered-harness | sync: vy_call op 10 (sync/seam.blood:358) | Vault is public material; log state also needs the mended flag between calls |
| `VaultLog.count` | glue | - | vy_call op 7 also gives it |
| `VaultLog.deltaFor` | covered-harness | sync: vy_call op 6 (sync/seam.blood:358) |  |
| `VaultLog.deltaPartsFor` | export missing | sync: VaultLog.delta_for (sync/log.blood:480), Delta.split (sync/log.blood:381) | vy_call ops 6 then 17 to compose |
| `VaultLog.deltaPartsForSketch` | export missing | sync: VaultLog.delta_for_sketch (sync/sketch.blood:216), Delta.split (sync/log.blood:381) | vy_call ops 9 then 17 to compose |
| `VaultLog.fingerprint` | covered-harness | sync: vy_call op 7 (sync/seam.blood:358) |  |
| `VaultLog.sketch` | covered-harness | sync: vy_call op 8 (sync/seam.blood:358) | rng: 16-byte salt |
| `VaultLog.summary` | covered-harness | sync: vy_call op 5 (sync/seam.blood:358) |  |
| `VaultLog.toBytes` | glue | - | serde of its own object; vy_call op 1 reads and writes the same JSON |
| `VaultLog.version` | covered-harness | sync: vy_call op 7 (sync/seam.blood:358) | op 7 gives len, version, batch count and fingerprint together |
| `deltaChanges` | export missing | sync: Delta.unpack (sync/packed.blood:155), Delta.parse (sync/log.blood:263) | ffi: choice by first byte and the count (about 8 lines); ops 16 and 3 give the JSON only |
| `deviceEntry` | logic missing | behind: reads the format only (behind/lib.blood:58) | ffi: ~10 lines: name cut to 64 characters, note {"w":n}, record id |
| `newPqIdentitySeed` | covered-harness | pqid: vq_generate (pqid/seam.blood:31) | rng |
| `openDevicePackage` | logic missing | device: vb_device_open (device/seam.blood:18) | callback: device key ECDH; ffi: ~55 lines: package JSON, recent-<n> ids, size check |
| `openUnsyncedNote` | covered | share: vb_share_note_open (share/seam.blood:38) | callback: device key ECDH; Blood takes a vc_device handle instead |
| `ownIdentity` | export missing | pairing: Pin.from_identity (pairing/pairing.blood:204) | callback; vpr_identity op 1 takes software key bytes only and gives a 33-byte P-256 key, ffi 65 |
| `packDelta` | covered-harness | sync: vy_call op 15 (sync/seam.blood:358) | ffi gives the input back when it cannot be packed |
| `packSummary` | covered-harness | sync: vy_call op 13 (sync/seam.blood:358) | ffi gives the input back when it cannot be packed |
| `qrLink` | covered-harness | pairing: vpr_offer op 5 (pairing/seam.blood:242) | the QR text carries the offer secret |
| `qrWithTailcat` | covered | vaults: vb_vaults_qr_route (vaults/seam.blood:82) | the QR text carries the offer secret |
| `qrWithVault` | covered | vaults: vb_vaults_qr (vaults/seam.blood:75) | the QR text carries the offer secret |
| `readOffer` | export missing | pairing: Offer.from_qr (pairing/pairing.blood:424) | vpr_offer op 2 gives raw offer bytes; fields and the 65-byte key form remain; QR holds a secret |
| `sealDevicePackage` | logic missing | device: vb_device_seal, vb_device_quick_view (device/seam.blood:11, :25) | ffi: ~55 lines: package JSON, Recent marks, 512 KiB cap; rng |
| `sealUnsyncedNote` | covered | share: vb_share_note_seal (share/seam.blood:24) | rng (from the crypto seam); site and username sealed to the device's public key |
| `sketchFingerprint` | export missing | sync: Sketch.unpack (sync/sketch.blood:172), Sketch.fingerprint (sync/sketch.blood:51) | no op returns the fingerprint of a received sketch |
| `splitQr` | covered | vaults: vb_vaults_split_qr (vaults/seam.blood:92) | the QR text carries the offer secret |
| `unpackSync` | export missing | sync: Summary.unpack (sync/packed.blood:100), Delta.unpack (sync/packed.blood:155) | ops 14 and 16; ffi chooses by first byte, else passes the bytes through |
| `unseenDevices` | covered | behind: vb_behind_unseen_devices (behind/seam.blood:12) | Rust logic is in vulti-ffi, already ported |

### Sharing

| Call | Status | In Blood | Note |
|---|---|---|---|
| `UnlockedVault.acceptedIdOf` | export missing | vault: open_entry (vault/session.blood:353); sync: vy_call ops 24, 25 (sync/seam.blood:358) | open, then one of two ids |
| `UnlockedVault.memberSaveAllowed` | logic missing | vault: UnlockedVault.open_entry (vault/session.blood:353); sync: vy_call ops 21, 22, 23, 27, 28 | ffi: ~45 lines, the rule which member saves are taken |
| `acceptedEntryId` | covered-harness | sync: vy_call op 24 (sync/seam.blood:358) | - |
| `acceptedSaveId` | covered-harness | sync: vy_call op 25 (sync/seam.blood:358) | - |
| `memberShare` | logic missing | - | ffi: ~12 lines: a member's own choice in place of the default |
| `openSharePackage` | logic missing | share: vb_share_open (share/seam.blood:17); blob: is_blob_id (blob/blob.blood:62) | callback: device key ECDH; ffi: ~100 lines: package JSON, checks, limits |
| `sealSharePackage` | logic missing | share: vb_share_seal (share/seam.blood:10) | ffi: ~130 lines: package JSON, key filter, dropping notes over 384 KiB; rng |
| `setMemberShare` | logic missing | - | ffi: ~12 lines: sets a member's own choice |
| `shareKinds` | glue | item: vb_item_kinds (item/seam.blood:11) | constant table of 8 rows; Blood has the item names, not the order nor the login and file rows |
| `shareMemberSaves` | logic missing | - | ffi: ~25 lines: adds accepted ids to the own choice or the default |
| `shareOwnChoice` | logic missing | - | ffi: ~15 lines: own choice on, copying the default, or off |
| `shareStatusEntry` | logic missing | - | ffi: ~30 lines, the member status record's JSON format |
| `shareableKinds` | logic missing | item: Item.photos | ffi: ~50 lines: share_kind and photo_ids, what may ever be shared |
| `sharedBlobs` | logic missing | - | ffi: ~7 lines on top of shared_logins |
| `sharedDigest` | logic missing | share: vb_share_digest (share/seam.blood:61) | ffi: ~65 lines: what is hashed and in which order, also names of secret keys |
| `sharedEntry` | logic missing | - | ffi: ~330 lines: SharedNote, timed marks, own choices, ask-first grants (shared with reconcile's merge) |
| `sharedLogins` | logic missing | quick: shared_item (quick/build.blood:398) | ffi: ~110 lines with share_kind: which entries and fields go to members |
| `sharedIds` | logic missing | quick: shared_item (quick/build.blood:398); item: vb_item_photos (item/seam.blood:67) | ffi: choice filter, shared_secrets, shared_logins, share_kind, photo_ids, about 130 lines |

### Co-signers

| Call | Status | In Blood | Note |
|---|---|---|---|
| `UnlockedVault.cosignProof` | covered-harness | vault: vv_call op 40 (vault/seam.blood:364); vault: UnlockedVault.cosign_proof (vault/session.blood:480) | session given as its secret at each call |
| `UnlockedVault.cosignProofOk` | covered-harness | vault: vv_call op 41 (vault/seam.blood:364); vault: UnlockedVault.cosign_proof_ok (vault/session.blood:488) | session given as its secret at each call |
| `UnlockedVault.cosignerPieces` | covered-harness | vault: vv_call op 35 (vault/seam.blood:364); vault: UnlockedVault.cosigner_pieces (vault/session.blood:89) | session given as its secret at each call |
| `cosignUnlock` | logic missing | unlock: vun_partial (unlock/seam.blood:74); cosign: vco_is_cosigner (cosign/seam.blood:110) | ffi: allowed-challenge check (oracle guard) and adding k share, about 15 lines; rng |
| `cosignerFirstId` | glue | cosign: FIRST (cosign/cosign.blood:21) | constant 6 |
| `cosignerLastId` | glue | cosign: LAST (cosign/cosign.blood:23) | constant 15 |
| `enrollCosigner` | covered-harness | cosign: vco_enroll_finish (cosign/seam.blood:142) | returns share JSON, not a handle; ffi strips and adds the v3 wrapper |
| `enrollPart` | covered-harness | cosign: vco_enroll_part (cosign/seam.blood:118) | share as JSON without the ffi v3 wrapper |
| `newEnrollSeed` | covered-harness | shares: vsh_system (shares/seam.blood:107) | rng; 32 system random bytes, nothing else |
| `nextCosignerId` | covered-harness | cosign: vco_next_id (cosign/seam.blood:113) | takes public shares JSON; uses only the public part of the share |
| `openEnrollPart` | covered-harness | cosign: vco_open_part (cosign/seam.blood:205) | callback: device key ECDH |
| `sealEnrollPart` | covered-harness | cosign: vco_seal_part (cosign/seam.blood:178) | rng |
| `shareWithCosigner` | export missing | cosign: vco_public op 0 (cosign/seam.blood:154); cosign: with_cosigner (cosign/cosign.blood:135) | export gives the public part only; putting it back into the key share has no export; ffi also keeps dealt_k |

### Emergency key

| Call | Status | In Blood | Note |
|---|---|---|---|
| `EmergencyKey.open` | covered-harness | emergency: vem_call op 6 (emergency/seam.blood:212) | op 6 also needs the own share and gives epoch, spare and share at once, no handle |
| `EmergencyKey.epoch` | glue | - | field; 0 for a hidden key |
| `EmergencyKey.isHidden` | glue | - | which kind the handle holds |
| `EmergencyKey.isKeyOf` | covered-harness | emergency: vem_call op 14 (emergency/seam.blood:212) | constant-time compare of two keys |
| `EmergencyKey.shareFor` | covered-harness | emergency: vem_call op 6 (code), 12 (hidden) (emergency/seam.blood:212) | op 6 opens the code again (slow stretch) at each call |
| `HiddenPicture.init` | covered-harness | emergency: vem_call op 8 (emergency/seam.blood:212) | rng; gives the 16 key bytes, not a handle |
| `HiddenPicture.decoy` | covered-harness | emergency: vem_call op 8 (emergency/seam.blood:212) | rng; the same as init |
| `HiddenPicture.fromBytes` | glue | emergency: HiddenKey.from_bytes (emergency/emergency.blood:534) | only a length check (16) |
| `HiddenPicture.bytes` | glue | emergency: HiddenKey.to_bytes (emergency/emergency.blood:531) | returns the 16 held bytes |
| `HiddenPicture.seal` | covered-harness | emergency: vem_call op 9 (emergency/seam.blood:212) | rng |
| `KeyShare.hasEmergencyKey` | glue | emergency: EMERGENCY_ID (emergency/emergency.blood:53) | field test: members hold id 4 |
| `KeyShare.withSealedKey` | glue | - | copies the share with one field set |
| `decoyEmergencyCode` | logic missing | emergency: vem_call op 4 (emergency/seam.blood:212) | rng; ffi: ~6 lines, refusal of a passphrase equal to the vault name; its parts (normalise, length) are in Blood |
| `decoyEmergencyKey` | logic missing | emergency: vem_call op 2 (emergency/seam.blood:212) | rng; ffi: ~6 lines, refusal of a passphrase equal to the vault name; its parts (normalise, length) are in Blood |
| `emergencyDecoySealed` | covered-harness | emergency: vem_call op 10 (emergency/seam.blood:212) | rng |
| `emergencyDeviceId` | glue | emergency: EMERGENCY_ID (emergency/emergency.blood:53) | constant 4 |
| `emergencyMembers` | covered-harness | emergency: vem_call op 15 (emergency/seam.blood:212) | - |
| `isEmergencyKey` | covered-harness | emergency: vem_call op 5 (emergency/seam.blood:212) | - |
| `minPassphraseLength` | glue | emergency: MIN_PASSPHRASE (emergency/emergency.blood:88) | constant 8 |
| `restoreUnlock` | export missing | actlog: backup_public (actlog/backup.blood:333); emergency: HiddenKey.spare_from, restore_pair (emergency/emergency.blood:627,462); vault: VaultPublic.restore (vault/public.blood:237) | va_call 23, vem_call 13 and 7, vv_call 22; op 7 takes hidden keys only; ffi chooses share or hidden key; rng |
| `sealEmergencyCode` | logic missing | emergency: vem_call op 3 (emergency/seam.blood:212) | rng; ffi: ~6 lines, refusal of a passphrase equal to the vault name; its parts (normalise, length) are in Blood |
| `sealEmergencyKey` | logic missing | emergency: vem_call op 1 (emergency/seam.blood:212) | rng; ffi: ~6 lines, refusal of a passphrase equal to the vault name; its parts (normalise, length) are in Blood |
| `spareKeyId` | glue | emergency: SPARE_ID (emergency/emergency.blood:55) | constant 5 |

### SSH

| Call | Status | In Blood | Note |
|---|---|---|---|
| `KeyShare.hasSigningRoot` | glue | - | field test |
| `KeyShare.sshNewKey` | export missing | sshroot: vr_public_key (sshroot/seam.blood:258); sshroot: vr_key_blob (sshroot/seam.blood:67); shares: vsh_system (shares/seam.blood:107) | rng: 16-byte key id; three exports to compose |
| `KeyShare.sshSealedShare` | export missing | seal: vs_seal_kept (seal/kept_seam.blood:9); shares: KeyShare.to_json (shares/sharing_ed.blood:572) | rng; taking the root share out as JSON, then sealing |
| `SshShare.cosign` | export missing | sshroot: vr_cosign (sshroot/seam.blood:300); sshroot: vr_public_key (sshroot/seam.blood:258); sshroot: vr_key_blob (sshroot/seam.blood:67) | rng; vr_cosign takes the key blob as input, ffi derives it from key_id |
| `SshShare.deviceId` | glue | - | field |
| `SshShare.sign` | covered-harness | sshroot: vr_commit (sshroot/seam.blood:267); sshroot: commit (sshroot/root.blood:308) | rng; Blood export drops the nonces and vr_sign_share makes them again from the random bytes; no handle |
| `SshSignSession.commitment` | glue | - | field, public |
| `SshSignSession.finish` | export missing | sshroot: vr_sign_share (sshroot/seam.blood:284); sshroot: vr_aggregate (sshroot/seam.blood:316); sshroot: vr_signature (sshroot/seam.blood:103); sshroot: vr_public_key (sshroot/seam.blood:258) | four exports to compose; nonces are taken once from the handle |
| `sshAgentBodyLength` | covered | helpers/ssh_agent: vb_ssh_body_length (helpers/ssh_agent/seam.blood:108); sshroot: vr_agent_body_length (sshroot/seam.blood:157) | - |
| `sshAgentFailure` | covered-harness | sshroot: vr_agent_failure (sshroot/seam.blood:202) | constant frame |
| `sshAgentIdentities` | covered-harness | sshroot: vr_agent_identities (sshroot/seam.blood:185) | - |
| `sshAgentRequest` | covered | helpers/ssh_agent: vb_ssh_request (helpers/ssh_agent/seam.blood:92); sshroot: vr_agent_request (sshroot/seam.blood:163) | - |
| `sshAgentSignature` | covered-harness | sshroot: vr_agent_signature (sshroot/seam.blood:178) | - |
| `sshAuthorizedKey` | covered-harness | sshroot: vr_authorized_key (sshroot/seam.blood:84); helpers/ssh_agent: vb_ssh_key_line (helpers/ssh_agent/seam.blood:127) | vb_ssh_key_line checks a P-256 point by callback |
| `sshDescribe` | covered-harness | sshroot: vr_signable (sshroot/seam.blood:120); helpers/ssh_agent: vb_ssh_signable (helpers/ssh_agent/seam.blood:114) | vb_ssh_signable has a second port, its P-256 point check by callback |
| `sshDeviceKey` | covered-harness | sshroot: vr_key_blob (sshroot/seam.blood:67) | kind 2; vb_ssh_blob does it with the point check by callback |
| `sshDeviceSignature` | covered-harness | sshroot: vr_signature (sshroot/seam.blood:103) | kind 2 reads DER; vb_ssh_signature takes r and s, not DER |
| `sshFingerprint` | covered-harness | sshroot: vr_fingerprint (sshroot/seam.blood:96); helpers/ssh_agent: vb_ssh_fingerprint (helpers/ssh_agent/seam.blood:142) | vb_ssh_fingerprint gets SHA-256 by callback |
| `sshKeyBlob` | covered-harness | sshroot: vr_authorized_key_blob (sshroot/seam.blood:90); helpers/ssh_agent: vb_ssh_key_line_blob (helpers/ssh_agent/seam.blood:136) | vb_ssh_key_line_blob checks a P-256 point by callback |
| `sshKeyIdField` | glue | sshroot: KEY_ID (sshroot/ssh.blood:32) | constant |
| `sshOpenShare` | export missing | seal: vs_open_kept (seal/kept_seam.blood:22); shares: KeyShare.from_json (shares/sharing_ed.blood:680) | callback: device key ECDH; then parses the root share; 16 KiB cap is ffi, 1 line |
| `sshSignerField` | glue | sshroot: SIGNER (sshroot/ssh.blood:35) | constant |
| `sshSignerTwo` | glue | sshroot: SIGNER_TWO (sshroot/ssh.blood:37) | constant |

### Quick access (locked)

| Call | Status | In Blood | Note |
|---|---|---|---|
| `QuickKeyMemo.init` | glue | - | empty map; ffi-only type |
| `QuickKeyMemo.open` | logic missing | vault: UnlockedVault.open_local (vault/session.blood:467) | ffi: parsing, device-key check, empty memo on any failure, about 25 lines; opening is vv_call op 39 |
| `QuickKeyMemo.clear` | glue | - | wipes and empties the map |
| `QuickKeyMemo.count` | glue | - | tests, says its comment |
| `QuickKeyMemo.seal` | logic missing | vault: UnlockedVault.seal_local (vault/session.blood:456) | ffi: framing of the key and memo entries, about 15 lines; sealing itself is vv_call op 38; rng |
| `QuickStore.init` | glue | - | empty store; Store.new (quick/quick.blood:819) exists |
| `QuickStore.fromBytes` | glue | - | serde; vq_call op 9 reads and writes the same JSON |
| `QuickStore.rebuild` | covered-harness | quick: vq_call op 16 (quick/seam.blood:405) | OWNER: vault::Entry has no Drop, so these plaintext entries are freed unwiped (import and list use Zeroizing). callback, rng |
| `QuickStore.rebuildRanked` | logic missing | quick: Store.rebuild_ranked (quick/build.blood:464) | ffi: Memoized key and trimming the memo to used points, about 35 lines; memo changes; callback, rng |
| `QuickStore.rebuildWith` | logic missing | quick: Store.rebuild_ranked (quick/build.blood:464) | ffi: Memoized key and trimming the memo to used points, about 35 lines; memo changes; callback, rng |
| `QuickStore.find` | export missing | quick: Store.find (quick/quick.blood:1022); totp: vb_totp_is_owner_marker (totp/seam.blood:60) | vq_call op 2, then ffi found_out turns an owner-marker code into owner_code; callback |
| `QuickStore.findWithFiles` | export missing | quick: Store.find_with_files (quick/quick.blood:1046); totp: vb_totp_is_owner_marker (totp/seam.blood:60) | vq_call op 3, then the owner-marker step of found_out; callback |
| `QuickStore.get` | logic missing | quick: Store.get (quick/quick.blood:987) | ffi: drops passkey-only rows and strips passkeys, about 5 lines; vq_call op 1 returns them; callback |
| `QuickStore.toBytes` | glue | - | serde; slots are sealed |
| `QuickStore.upsert` | covered-harness | quick: vq_call op 5 (quick/seam.blood:405) | OWNER: holds the store mutex during the biometric prompt; get and find clone first to avoid that. callback, rng |
| `QuickStore.upsertEdit` | covered-harness | quick: vq_call op 6 (quick/seam.blood:405) | OWNER: holds the store mutex during the biometric prompt, as upsert. callback, rng |
| `changedSince` | covered | device: vb_device_changed_since (device/seam.blood:52) | - |
| `quickFindInEntriesRanked` | covered-harness | quick: vq_call op 12 (quick/seam.blood:405); quick: find_in_entries_ranked (quick/build.blood:545) | Public Suffix List by callback; ffi turns the owner marker code into owner_code when converting |

### Sites

| Call | Status | In Blood | Note |
|---|---|---|---|
| `normalizeHost` | covered-harness | sites: vs_call op 1 (sites/seam.blood:33); sites: normalize_host (sites/rules.blood:85) | Public Suffix List by callback, not in Blood |
| `siteClean` | covered-harness | sites: vs_call op 10 (sites/seam.blood:33) | the address may hold a password |
| `siteLabels` | covered-harness | sites: vs_call op 16 (sites/seam.blood:33) | suffix list is a host callback |
| `siteLookup` | covered-harness | sites: vs_call op 12 (sites/seam.blood:33) | suffix list is a host callback |
| `siteOfLogin` | covered-harness | sites: vs_call op 3 (sites/seam.blood:33) | suffix list is a host callback |
| `siteToStore` | covered-harness | sites: vs_call op 14 (sites/seam.blood:33) | suffix list is a host callback |
| `siteWithoutWww` | covered-harness | sites: vs_call op 13 (sites/seam.blood:33) | suffix list is a host callback |

### Pictures

| Call | Status | In Blood | Note |
|---|---|---|---|
| `EmergencyKey.fromPicture` | covered | picture_key: vb_picture_key_find (picture_key/seam.blood:160) | gives the 16 key bytes, not a handle |
| `HiddenPicture.hide` | covered | picture_key: vb_picture_key_hide (picture_key/seam.blood:629) | slow; also gives the step used |
| `emergencyGalleryCount` | glue | picture_gallery: vb_picture_gallery_info (picture_gallery/seam.blood:66) | constant |
| `emergencyGalleryPicture` | covered | picture_gallery: vb_picture_gallery_gallery (picture_gallery/seam.blood:111) | caller must take index % GALLERY and clamp the sides to 16..4096 |
| `emergencyGalleryStyle` | covered | picture_gallery: vb_picture_gallery_name_of (picture_gallery/seam.blood:89) | - |

### Files

| Call | Status | In Blood | Note |
|---|---|---|---|
| `EntryIndex.countIn` | covered | list_model: vb_list_model_files (list_model/seam.blood:89) |  |
| `EntryIndex.filesFound` | covered | list_model: vb_list_model_files (list_model/seam.blood:89) |  |
| `EntryIndex.filesIn` | covered | list_model: vb_list_model_files (list_model/seam.blood:89) |  |
| `EntryIndex.folders` | covered | list_model: vb_list_model_files (list_model/seam.blood:89) | Rust order is the move-target list without its first; the export lists all folders by bytes |
| `EntryIndex.moved` | covered | list_model: vb_list_model_files (list_model/seam.blood:89) |  |
| `fileBlobId` | covered | blob: vb_blob_id (blob/seam.blood:19) | - |
| `folderPath` | covered | blob: vb_blob_folder_path (blob/seam.blood:10) | - |
| `isFileBlobId` | covered | blob: vb_blob_is_id (blob/seam.blood:31) | - |
| `maxBlobSize` | glue | blob: MAX_BLOB (blob/blob.blood:16) | constant |
| `maxFileSize` | glue | blob: MAX_FILE (blob/blob.blood:14) | constant 16 MiB |
| `openFile` | covered | blob: vb_blob_open (blob/seam.blood:56) | takes size, id and key of the FileRef |
| `sealFile` | covered | blob: vb_blob_seal (blob/seam.blood:39) | rng, through the host crypto service |
| `fileSize` | covered | list_model: vb_list_model_text (list_model/seam.blood:131) |  |
| `fileType` | covered | list_model: vb_list_model_text (list_model/seam.blood:131) | Blood says FILE where Rust gives an empty text |
| `folderMoved` | covered | list_model: vb_list_model_files (list_model/seam.blood:89) | ask with one made-up file in the folder; not listed means unchanged |
| `folderNamed` | export missing | list_model: named (list_model/file_tree.blood:165) | vb_list_model_files counts parents of taken as taken; same only when taken holds its parents |
| `foldersInOrder` | export missing | list_model: by_key (list_model/file_tree.blood:88), move_targets (list_model/file_tree.blood:175) | vb_list_model_files adds parent folders; same only when the paths already hold their parents |
| `foldersInside` | export missing | list_model: subfolders (list_model/file_tree.blood:104) | vb_list_model_files adds parent folders; same only when the paths already hold their parents |

### Agent tools: ask-first grants

| Call | Status | In Blood | Note |
|---|---|---|---|
| `grantItem` | logic missing | - | ffi: which entries can be granted and which fields go, about 40 lines |
| `memberLogins` | logic missing | health: vb_health_analyze_with_usage (health/seam.blood:53); quick: shared_item (quick/build.blood:398) | ffi: member choice, ask-first split, health reasons, password groups, about 130 lines, plus shared_logins (about 130) |
| `runningGrants` | logic missing | - | ffi: live grants, still ask-first filter, about 45 lines, plus shared_ids, member_share and grant_item |
| `sealLoginGrant` | logic missing | share: vb_share_seal (share/seam.blood:10) | OWNER: plaintext JSON with passwords is never wiped (ssh_sealed_share wipes its own). ffi: note format, 1 to 50 limit, about 20 lines; rng |

### Setup, reshare, add device

| Call | Status | In Blood | Note |
|---|---|---|---|
| `KeyShare.isOneDevice` | glue | emergency: ONE_DEVICE_MEMBERS (emergency/emergency.blood:59) | field test: members are 1, 4 and 5 |
| `ReshareSession.init` | export missing | shares: s384/sed.reshare_deal (shares/sharing_p384.blood:418); seal: Poly.reshare (seal/pq_share.blood:142); sshroot: root_context (sshroot/root.blood:181) | rng; three deals composed; a vault without signing root deals a new one |
| `ReshareSession.dealing` | glue | shares: Dealing.to_json (shares/sharing_p384.blood:495) | serialises the held dealings of both curves as {v3,sign} |
| `ReshareSession.shareFor` | export missing | shares: DealerSecret.share_for (shares/sharing_p384.blood:65); seal: Poly.share_for (seal/pq_share.blood:149) | harness exports give shares only while dealing; JSON frame {x,k,s} only in ffi |
| `SetupSession.init` | export missing | shares: vsh_dkg_deal (shares/seam.blood:158); seal: vs_poly (seal/seam.blood:247); seal: Poly.new (seal/pq_share.blood:124) | rng; P-384 and Ed25519 dealings and, on member 1, the k polynomial; ffi: id check and holding them |
| `SetupSession.oneDevice` | export missing | shares: vsh_dkg_deal (shares/seam.blood:158); seal: vs_poly (seal/seam.blood:247); seal: Poly.new (seal/pq_share.blood:124) | rng; as init with members 1, 4, 5 |
| `SetupSession.twoDevices` | export missing | shares: vsh_dkg_deal (shares/seam.blood:158); seal: vs_poly (seal/seam.blood:247); seal: Poly.new (seal/pq_share.blood:124) | rng; as init with members 1, 2, 4 |
| `SetupSession.dealing` | glue | shares: Dealing.to_json (shares/sharing_p384.blood:495) | serialises the held dealings of both curves as {v3,sign} |
| `SetupSession.finalize` | export missing | shares: s384/sed.dkg_finalize (shares/sharing_p384.blood:370), KeyShare.with_pq, with_sign (:216, :223) | vsh_dkg_finalize per curve, then vsh_with; JSON frames {v3,sign}, {x,k,s} only in ffi; keeps dealt k in the handle |
| `SetupSession.members` | glue | - | field |
| `SetupSession.shareFor` | export missing | shares: DealerSecret.share_for (shares/sharing_p384.blood:65); seal: Poly.share_for (seal/pq_share.blood:149) | harness exports give shares only while dealing; JSON frame {x,k,s} only in ffi |
| `addDeviceFinalize` | export missing | shares: s384/sed.reshare_finalize (shares/sharing_p384.blood:430), dkg_finalize_from (:376); seal: sum (seal/pq_share.blood:195); sshroot: root_context (sshroot/root.blood:181) | P-384, Ed25519 root and k composed by the caller; members 1,2,4; JSON frames {v3,sign}, {x,k,s} only in ffi |
| `emergencyFinalize` | export missing | shares: s384/sed.reshare_finalize (shares/sharing_p384.blood:430), dkg_finalize_from (:376); seal: sum (seal/pq_share.blood:195); sshroot: root_context (sshroot/root.blood:181) | P-384, Ed25519 root and k composed by the caller; members from export_members; JSON frames {v3,sign}, {x,k,s} only in ffi |
| `newKeysFinalize` | export missing | shares: s384/sed.reshare_finalize (shares/sharing_p384.blood:430), dkg_finalize_from (:376); seal: sum (seal/pq_share.blood:195); sshroot: root_context (sshroot/root.blood:181) | P-384, Ed25519 root and k composed by the caller; members 1,4,5; JSON frames {v3,sign}, {x,k,s} only in ffi |
| `reshareFinalize` | export missing | shares: s384/sed.reshare_finalize (shares/sharing_p384.blood:430), dkg_finalize_from (:376); seal: sum (seal/pq_share.blood:195); sshroot: root_context (sshroot/root.blood:181) | P-384, Ed25519 root and k composed by the caller; members 1,2,3; JSON frames {v3,sign}, {x,k,s} only in ffi |

### Vault names and slots

| Call | Status | In Blood | Note |
|---|---|---|---|
| `VaultSlot.decoy` | covered | vaults: vb_vaults_derive_decoy (vaults/seam.blood:26) | callback in ffi; Blood takes a vc_device_new handle |
| `VaultSlot.derive` | covered | vaults: vb_vaults_derive (vaults/seam.blood:18) | callback in ffi; Blood takes a vc_device_new handle and gives a key handle to release |
| `VaultSlot.open` | covered | vaults: vb_vaults_open (vaults/seam.blood:53) |  |
| `VaultSlot.seal` | covered | vaults: vb_vaults_seal (vaults/seam.blood:46) | rng |
| `VaultSlot.tag` | glue | - | stored field; vb_vaults_derive returns it |
| `decoyVaultSlot` | covered | vaults: vb_vaults_decoy (vaults/seam.blood:61) | rng |
| `normalizeVaultName` | covered | vaults: vb_vaults_normalize (vaults/seam.blood:10) |  |
