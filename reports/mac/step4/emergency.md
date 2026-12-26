# Step 4: emergency keys

**An experiment. No cryptographer has read the code that joins the ports; no Swift was compiled.** Linux x86-64. Rust `3f6bfc16`.

22 calls of vulti-ffi's `lib.rs` over `blood/emergency`, `blood/vaults` and `blood/picture_key`: `mac/blood-ffi/emergency.blood`, `schema/11-emergency.toml`. Two new objects: `HiddenPicture` and `EmergencyKey`.
`restoreUnlock` is in `opening.md`.

`normalize_vault_name`: `blood/vaults` was made after Rust `11be3688`; `vaults.rs` is the same file at `3f6bfc16` (one git blob, `62526145`).

## Results
| Seed | Cases | Damaged arguments | Wrong | Traps |
|---|---|---|---|---|
| 1, both back ends | 60,591 | 4,660 | 0 | 0 |
| 2, both back ends | 61,842 | 4,724 | 0 | 0 |

Again on the library with all groups in it (174 exports): 58,865 and 61,362 cases, 0 wrong, 0 traps, both back ends, 23 of 23 broken copies. (The case program had changed since the table.)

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

## Keys in pictures: `HiddenPicture.hide`, `EmergencyKey.fromPicture`
A part of its own (`pictures`), as one `hide` takes from seconds to minutes on either side.

| Seed | Cases | Damaged arguments | Wrong | Traps |
|---|---|---|---|---|
| 1, both back ends | 1,684 | 210 | 0 | 0 |
| 2, both back ends | 1,684 | 203 | 0 | 0 |

10 of 10 broken copies caught. **Only 2 keys are hidden a seed** (4 in one earlier run of seed 1, own back end, 2,517 cases, 0 wrong): the marked pictures are the Rust's byte for byte. Each is read back as it is and after noise, a painted corner, a cut,
and turned round. The other 422 `hide` cases are refused before any work: sizes that are not the picture's, two sides whose product passes 2^64, shapes no key fits in. No picture of a fair shape that fails at every strength was tried.
More of both is in `older/picture_key.md`.

- With real hidden keys `isHidden`, `isKeyOf` (both answers) and `shareFor` (shares, and refusals of sealed bytes that were changed) are compared; before, that branch was tried only with a made-up export, now gone.
- `hide` copies the key out and lends the object no more, so a trap in the long part strands nothing. The work runs on Blood's task pool. In Swift the class's lock is held meanwhile.
- The marked picture is wiped in the library after it is handed over; in Swift it is a `Data` that cannot be.

## What is left in memory
`residue_emergency.c` (inputs by `residue_inputs.py`): 20 patterns: share 4's three scalars in four forms, passphrase, picture key in two forms, the AEAD key made of it, the stretched key. Both back ends alike.

| | off the stack | on it |
|---|---|---|
| alive; after each of the calls; after each refusal | 1 for each object that holds it | 0 |
| all ended | **0** | **0** |

- As first written, 2 to 9 copies of `x` and `k` stayed on the stack after `seal`, `open` and `shareFor`, and the passphrase after "it is the vault's name" (the normalised name is made in a buffer of
  `blood/vaults`, which does not wipe it). Now each such call works in a function of its own and then runs `blood/unlock`'s `cover_stack`, 96 KiB as in seal3.rs.
- Hiding a key and reading it back, the refusals of both: 1 copy for each living object, nowhere else, the pool's threads included; as 16 bytes, and as a byte for each of 16 bits.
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
