# Step 4: emergency keys

**An experiment. No cryptographer has read the code that joins the ports; no Swift was compiled.** Linux x86-64. Rust `3f6bfc16`.

20 calls of vulti-ffi's `lib.rs` over `blood/emergency` and `blood/vaults`: `mac/blood-ffi/emergency.blood`, `schema/11-emergency.toml`. Two new objects: `HiddenPicture` and `EmergencyKey`.
**Not here:** `HiddenPicture.hide`, `EmergencyKey.fromPicture` (picture_key is being changed), `restoreUnlock` (needs the vault).

`normalize_vault_name`: `blood/vaults` was made after Rust `11be3688`; `vaults.rs` is the same file at `3f6bfc16` (one git blob, `62526145`).

## Results
| Seed | Cases | Damaged arguments | Wrong | Traps |
|---|---|---|---|---|
| 1, both back ends | 60,591 | 4,660 | 0 | 0 |
| 2, both back ends | 61,842 | 4,724 | 0 | 0 |

23 of 23 broken copies caught, each call at least once. Two of them did not build at first; they were mended and run by themselves.
Deepest stack 111 KiB of 512, 96 of them the overwriting below.

**Stretching (2^20 rounds, 0.11 s here) was run some 100 times a seed**: 49 texts sealed on seed 1 (`sealEmergencyKey` 13, `sealEmergencyCode` 11, `decoyEmergencyKey` 12, `decoyEmergencyCode` 13), each
opened again. All other sealing cases are refused before it. The format lets a text name 2^10 to 2^24 rounds: the test program writes texts of 2^10 to 2^12, of all four versions, also with
scalars at or past the ends of their ranges, and over 1,200 opened keys a seed come from those.

Answers of each kind, counted from the cases of seed 1 (first run; the later one has more):

| Call | |
|---|---|
| the four that seal | too short 810; it is the vault's name 1,372; id not a key's 212; no share of `k` 6 |
| `emergencyKeyOpen` | opened 1,210; no emergency key 4,082; wrong passphrase 2,013 |
| `emergencyKeyShareFor` | a share 1,490; stale 2,868 (other epoch, other vault, signing root that does not match, no key id) |
| `hiddenPictureSeal` | sealed 487; id not a key's 684; no share of `k` 33 |
| `hiddenPictureFromBytes` | made 259; refused 262 |

**A hidden `EmergencyKey` cannot be made yet**, so `isHidden`, `isKeyOf` and `shareFor` have a branch no call reaches. It was tried in a build with one export more, `probe_hidden_key(16 bytes)`, that wraps
`HiddenKey.from_bytes` in `Opened.Hidden`; `VB_HIDDEN=1 vb-mac-cases 1 1 emergency` has the Rust hide and find three keys in pictures: 1,182 cases, 0 wrong, both back ends (`isKeyOf` both answers, `shareFor` 15 shares
and 204 refusals). That export is not in the library. **To be done again with the real `fromPicture`.**

## What is left in memory
`residue_emergency.c` (inputs by `residue_inputs.py`): 19 patterns: share 4's three scalars in four forms, passphrase, picture key, the AEAD key made of it, the stretched key. Both back ends alike.

| | off the stack | on it |
|---|---|---|
| alive; after each of the calls; after each refusal | 1 for each object that holds it | 0 |
| all ended | **0** | **0** |

- As first written, 2 to 9 copies of `x` and `k` stayed on the stack after `seal`, `open` and `shareFor`, and the passphrase after "it is the vault's name" (the normalised name is made in a buffer of
  `blood/vaults`, which does not wipe it). Now each such call works in a function of its own and then runs `blood/unlock`'s `cover_stack`, 96 KiB as in seal3.rs.
- The stretched key and the picture's AEAD key were never seen, so nothing shows that those three patterns would be found. Registers and copies in pieces were not looked at.
- Measured again with `objects.blood` and `test.c` of 49736586 (`objectEnd` overwrites the stack): this table. The older `objectEnd` left one copy of `x` on the stack.

## For a cryptographer
1. **What joins the ports:** `blood/vaults` decides whether a passphrase is the vault's name; `blood/emergency` does the rest. All draws are `getentropy`, through `key_shares.System`.
2. **What objects hold, until `objectEnd`:** `HiddenPicture` the 16 key bytes; `EmergencyKey` a share's `x`, `k` and signing root, or the 16 bytes. A code's `spare` is ciphertext and is freed as it is.
3. **A trap while one is lent** leaves it in memory, unwiped, till the process ends. `shareFor` and `hiddenPictureSeal` lend two objects at once: both are lost.
4. While a text is sealed (0.1 s here, more on a phone) the `KeyShare` is lent: a second thread is refused, or waits at the Swift lock. The Rust lets both go on.

## Owner
- `passphrase_ok` compares two `Option`s: when the vault's name is refused (empty, a control character, over 64) and the passphrase is too (over 64 characters), it says "passphrase is the vault name". Harmless while the
  app gives a name that exists.
- A scanned text may ask for 2^24 rounds, 16 times what Vulti writes: some 1.8 s here for a hostile QR code.
