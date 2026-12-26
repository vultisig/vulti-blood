# Step 4: the key share as an object

**An experiment. No cryptographer has read the code that joins the ports. Swift generated in part, never compiled.** Linux x86-64.

`KeyShare` of vulti-ffi over `blood/shares`: 13 calls (`fromBytes`, `toBytes`, `deviceId`, `epoch`, `members`, `hasEmergencyKey`, `isOneDevice`, `sealedKey`, `withSealedKey`, `publicShares`,
`hasSigningRoot`, `signingEpoch`, `vaultPublicKey`). `mac/blood-ffi/key.blood`, `schema/8-key.toml`. The share is in a slot of `std.hot`; Swift has a number.

## One key-share type for all ports

`unlock`, `cosign`, `emergency`, `seal` and `sshroot` each carry copies of `blood/shares` in a namespace of their own, so one text was five types. `gather.py` calls those namespaces
by one name, `key_shares`, and leaves out the files that are then equal: 107 files stay, 86 copies go. Nothing else in a file changes, and that is checked at each build: the names called back give the
file as committed. A library of the calls before this one came out with the same sha256 either way.

## Results

| Seed | Cases | Damaged arguments | Wrong | Traps |
|---|---|---|---|---|
| 1, both back ends | 65,525 | 1,897 | 0 | 0 |
| 2, both back ends | 63,952 | 1,856 | 0 | 0 |

14 of 14 broken copies caught, each call at least once (`withSealedKey`'s shows in `sealedKey`). The first run missed one: no share in it was past its first epoch. Deepest stack 24 KiB of 512; 107 since the calls that see a secret overwrite 96 KiB after them.

- Shares are made by vulti-ffi's own setup, for three devices, two, and one. Each blob is also written in 24 other ways (order, spaces, members unknown, twice, null or missing, hex in either case,
  epochs up to 2^32, one byte changed); some still read, and then every call is compared.
- Numbers that are closed, made up or of another kind are refused by every call.
- **Not the same as the Rust:** when a blob does not read, the Rust gives serde_json's words with a line and a column. Blood says "the JSON does not read", and the test takes all of serde's
  words for that one. The kind of error is compared.

## What is left in memory

`residue_key.c` looks for 16 bytes of each of three secrets (the share `x`, the share of `k`, the share of the signing root) as hex, big and little endian and Montgomery limbs. A planted
blob is found first. Copies off the stack, both back ends:

| | `x` | `k` | signing root |
|---|---|---|---|
| alive | 1 | 1 | 1 |
| two objects of it | 2 | 2 | 2 |
| **both ended** | **0** | **0** | **0** |
| **a damaged blob, refused** | **0** | **0** | **0** |

- **A leak was found and stopped here:** `KeyShare.release` of `blood/shares` takes the signing root's share out of its list and frees the list with a copy in it, one for each object. `parts_p384.blood`
  and `parts_ed.blood` wipe it in place before `release`. **The frozen port still has it for its other users.**
- **On the stack** there were 4 to 7 copies in frames that are gone. `fromBytes`, `toBytes`, `withSealedKey`, `publicShares` and `vaultPublicKey` now do their work in a function of its own and overwrite 96 KiB of stack
  after it (`blood/unlock`'s `cover_stack`, as seal3.rs): **0 on it** while alive and after. Registers were not looked at.

## For a cryptographer

1. **A trap while an object is lent** loses it: it answers no more, cannot be ended, and stays in memory unwiped until the app ends: `x`, `k`, the signing root, and on device 1 of a setup the whole `k` it
   dealt. The app must treat a trap as a lock and say so. Is that enough, or must the process end? Every export reads its arguments before it borrows, so that little is left that can trap.
2. **Dead stack frames** are overwritten by a function that the compiler does not know the purpose of: 96 KiB, more than any of these calls was seen to use. Nothing in the language promises it.
3. `withSealedKey` copies a share by way of its JSON text, which is wiped.
4. Slots are ordinary heap memory: not locked against swapping, as in the Rust.
