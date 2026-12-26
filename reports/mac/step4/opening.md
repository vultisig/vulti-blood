# Step 4: opening a vault

**An experiment. No cryptographer has read the code that joins the ports; no Swift was compiled.** Linux x86-64. Rust `3f6bfc16`.

10 calls: `Vault.fromBytes`, `toBytes`, `unlockChallenge`, `unlock`, `sealEntry`; `createVaultUnlocked`; `restoreUnlock`; `UnlockedVault.cosignerPieces`, `cosignProof`, `cosignProofOk`.
`mac/blood-ffi/opening.blood`, `schema/14-opening.toml`, over `blood/vault`, `blood/seal`'s `interpolate` (vault asks its host for it), `blood/emergency`'s `restore_pair` and `blood/actlog`'s backup head.
`parts_vault.blood` and `parts_emergency.blood` take a pair apart in the ports' namespaces; no logic. With them, all of step 4 that needs no vault log is there.

Two new objects. `Vault` holds nothing secret. `UnlockedVault` is the core's session alone: vulti-ffi's also remembers what it reconciled and listed, which comes with the calls of step 6 that need it.

`gather.py` now also calls `vault.unlock` and `vault.xchacha` by their sources' names: `blood/vault`'s copies are then the same text and left out. `blood/vault`'s copy of totp is the older one (`older/stale-copies.md`) and
stays apart as `vault.totp`; no call here reaches the three lines that differ.

## Results
`mac/differential/run.sh 1 opening`, on the library with all groups in it (184 exports):

| Seed | Cases | Damaged arguments | Wrong | Traps |
|---|---|---|---|---|
| 1, both back ends | 24,837 | 3,233 | 0 | 0 |
| 2, both back ends | 25,318 | 3,267 | 0 | 0 |

20 of 20 broken copies caught, each call at least once. In the run itself 18: one did not build, and one (the two restored shares the other way round) was named for the wrong call; both were mended and run by themselves. Deepest stack 165 KiB of 512.
In a first trial 16 answers of `objectEnd` were counted wrong: random bytes the case program had left over, not the library.

- **Vaults** are made in the library itself from its own setup of three devices, two, and one, because only device 1's share knows the `k` it dealt. The share keeps it through `withSealedKey` and
  `shareWithCosigner` (that one was untested until now) and loses it through its blob: each tried.
- **`unlock`**: any two members, three, none, one, one twice; 40 pairs a vault spoiled in 16 ways (another vault's partial, `k`, point or proof; ids and epochs; points that are none; JSON written otherwise);
  public shares and vault blobs changed; another vault's.
- **`restoreUnlock`**: a code and a code, a code and a hidden picture, each order, all pairs of six codes (a spare that does not open, another epoch, a wrong share of `k`), heads damaged in 6 ways, another vault's.
- What an `UnlockedVault` holds never leaves it, so two are compared by the tags and the code pieces they make.
- **Not the same as the Rust:** serde_json's words, as everywhere (`key.md`).

## Order, and what is lent
Partials are read first, then the public shares, as in the Rust. `createVaultUnlocked` and `restoreUnlock` take what they need out of the shares and keys and give them back **before** the vault's keys are made; `unlock` lends only
the public `Vault`. So a trap in the long part strands no share. A trap in `cosignerPieces` or the two proofs strands the session: `m`, `k` and every key made of them stay in memory, unwiped, till the process ends.

`restoreUnlock` may be given one key twice, as in the Rust: the library lends it once. **The Swift must do the same**, as its lock is not one that the same thread can take twice, and must take two locks in one order.

When there are no slots left (65,536) a call that makes two or four objects ends the ones it had made.

## What is left in memory
`residue_opening.c`, 50 patterns worked out from the draws by `residue_opening.py`: `m`; the author and code-piece keys; the seeds of the ML-KEM and ML-DSA keys; the P-384 entry and retire scalars; `k`; the three
members' `x` and `k`; scalars in four forms; a login's password and one-time code; a passphrase. Both back ends alike.

| | off the stack | on it |
|---|---|---|
| a session open (made, opened by two, restored) | 1 of each key | 0 |
| after each call and each of 7 refusals | what the living objects hold | 0 |
| the session ended | what the shares hold | 0 |
| all ended | **0** | **0** |

Not looked for: the key that wraps `m` (`x·R` and `k` hashed) and the shares' points. Registers were not looked at.

## For a cryptographer
1. **What joins the ports:** `opening.blood`'s `Shamir` layer turns `(id, 32 bytes)` into `blood/seal`'s shares and `k` back into bytes; `read_partial` pairs each `k_j` with the id **in** its partial, as the Rust does; `Pair` goes from
   `blood/emergency` to `blood/vault` as it is. That is all the glue there is between secrets.
2. **What is held** while a vault is open: `m`, `k` and all keys of `vault3.rs`, in one block and two seeds, wiped at `objectEnd`.
3. The app must end the session at lock. In Swift that is when the last reference goes, or `close`.

## Swift
`VbMac.swift` has the ten calls. **The app's classes `Vault` and `UnlockedVault` are not written:** the app calls 15 more methods of them that Blood does not have yet, and half of a class cannot be replaced (`BloodKeys.swift` says why).
