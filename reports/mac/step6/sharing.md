# Sharing: the record, members, packages and grants

23 exports for the group's 22 calls (`openSharePackage` is two), and the merge of the sharing record that `reconcile` asks for.
Files: `mac/blood-ffi/sharing.blood` (the record, its merge, members' choices), `grants.blood` (what goes to members, packages, Ask first,
grants, taking saves in), `wire_codes.blood` (an addition to `mac.wire`), `sharing_check.blood` (one export, for the test alone).
Almost all of it is vulti-ffi's own logic. From ports: blood/quick's `shared_item`, blood/health, blood/seal, blood/sync's rules.

## Checked
Against vulti-ffi at 3f6bfc16, seeds 1 and 2, scale 1, both back ends (sha256 0abacea6fe46b88e own, 448f4fca5721406c clang):
67,130 and 67,247 cases, 16,314 and 16,362 damaged arguments, **0 wrong, 0 traps**. Deepest stack 131 of 512 KiB.
- **The merge** has no call of its own in vulti-ffi. 1,500 sets of one to five versions of the record, with up to three status records, are
  sealed into the log of a real vault, and `shared_state_of` must say what `UnlockedVault.reconcile` then says is shared, `base` and dates too.
  Versions are `sharedEntry`'s, of states that were read and changed, and JSON written by hand (left out, doubled, of another type, as arrays).
- **What must never be shared**: `every_field` takes each item kind, and five that are none, with 34 fields and more, all at once and one by one,
  everything shared, and asserts in the Rust, by a list written by hand, what comes out: a card's holder, number and expiry; an ID's six; Wi-Fi name and
  password; an SSH key's `public_key`, `key_id`, `signer`; a note's title and text; of a secret key nothing. Never a code, a login page, an earlier
  password, a folder, a photo of a card or an ID, a deleted or retired entry. Blood must then say the same bytes.
- **Sizes**: packages of 393,216 bytes, one less and one more, in each of the three steps (notes go, secure notes go, refused); 0, 1, 50 and 51 logins in a grant;
  4,096 ask-first logins and more.
- **Which branches are reached**: no coverage tool here reads this compiler's data. Known by 67 broken copies
  (`broken/sharing.txt`), at least one a call, each a condition, a tie, a limit or a field taken out: **67 of 67 caught**, own back end. One was missed at first (a note's
  Edit under "all notes"): cases were added for it and for released sites, and the three copies of that call built and run again.
- Not reached: the random source failing (the Rust panics; here -1); an answer past 2 GiB.

## Differs from the Rust
- Dictionaries are lists of records (`roster`, `shareableKinds`, `ranges`), in the order of their names.
- serde_json's words are "the JSON does not read", as everywhere.
- `openSharePackage`: `openSharePackageBegin(ownKey, sealed)` gives the point, `openSharePackageFinish(ownKey, sealed, sharedSecret)` the package. Nothing is
  kept between. When the key refuses, the app throws its own error; the Rust threw `DeviceKey` with it. An answer that is not 32 bytes is `DeviceKey`, with the Rust's words.
- The Rust leaves a package's and a grant's JSON, with its passwords, in freed memory. Here it is wiped.
- The entry of `sharedEntry` and `shareStatusEntry` comes without a throw: the Rust's error can not happen.

## In memory
`residue_sharing` makes 30 looks, after each call and after refusals (no key, a frame cut short, no room, damaged): **nothing left, both back ends**. A copy with one wipe taken out is seen (32 copies).
The entries that `sharedLogins`, `memberLogins`, `grantItem`, `runningGrants` and `openSharePackageFinish` give lie in the caller's buffer: the app's to wipe.

## For a cryptographer
- No choice was made here: a package and a grant are sealed by blood/seal under `vulti/share/v1`, as share.rs does. A grant and a package have one label; `t` in the grant's JSON tells them apart, as in the Rust.
- The digest is SHA-256 over `vulti/shared-digest/v1` and each part with its length in front, by std.crypto, with no second copy of the parts.
- No object holds a secret of these calls. `acceptedIdOf` and `memberSaveAllowed` borrow the open vault while they open one record: a trap there loses the session, unwiped (its keys).
- The device's shared x is in the caller's hands between the two halves, for as long as the app keeps it.

## OWNER
1. `share_kind` lets a **retired** entry's photos count and a retired item's photos stay unshared: as meant. But a photo whose item was deleted, and that lies outside "Scans", can be shared again.
2. `sealSharePackage` and `sealLoginGrant` (Rust) never wipe the plaintext JSON.
3. `shared_entry` dates a change one past the latest part. With a part dated at the end of the clock's range that is 0 in a release build (a panic in a debug one): every later change then loses to what is there.
4. Two versions that hold a grant of one id with other contents keep the newest version's; such grants are never written by the apps.
5. `parse_hex` takes "+f" for a byte. Harmless, ported.

## For the lead
- `main.rs`: `mod sharing;` and `("sharing", sharing::cases)` at the end of the list. `residue.sh`: `residue_sharing`, its input from `residue_sharing.py`. Nothing in build.sh, objects.blood, test.c or common.rs.
- `sharing_check.blood` and `schema/18-sharing-check.toml` go when `unlockedVaultReconcile` is in; the cases of `reconciled` in `sharing.rs` then have to go through it, and the lines of `broken/sharing.txt` for `shared_state_of` be renamed.
