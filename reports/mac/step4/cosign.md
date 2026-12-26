# Step 4: co-signers

**An experiment. No cryptographer has read the code that joins the ports; no Swift was compiled.** Linux x86-64. Rust `3f6bfc16`.

All of vulti-ffi's `cosigner.rs` but `UnlockedVault`'s three methods (`cosignerPieces`, `cosignProof`, `cosignProofOk`): 15 calls as 16 exports, over `blood/cosign`, `blood/unlock`, `blood/seal`:
`mac/blood-ffi/cosign.blood`, `parts_cosign.blood` (adds one wipe to the port's namespace, no logic), `schema/12-cosign.toml`. Beyond the task's list: `isCosignerId`, `shareWithoutCosigner`,
`shareCosigners`, `proveHoldsShare`, `verifyHoldsShare`.

## Results
| Seed | Cases | Damaged arguments | Wrong | Traps |
|---|---|---|---|---|
| 1, both back ends | 102,801 | 10,447 | 0 | 0 |
| 2, both back ends | 102,658 | 10,485 | 0 | 0 |

Again on the library with all groups in it (172 exports): 102,646 and 102,943 cases, 0 wrong, 0 traps, both back ends, 20 of 20 broken copies.

20 of 20 broken copies caught, each call at least once. Two of them did not build at first; they were mended and run by themselves.
Deepest stack 112 KiB of 512, 96 of them overwriting.

## `cosignUnlock` is no oracle: 11,697 cases a seed
Same order as the Rust: the share must be a co-signer's (id 6 to 15); the challenge must be a point; it must be the same point as one of `allowed`, whose entries that are no points are passed over. Only then
is the share used. The case program asserts, on the Rust, that these are answered or refused; the library must then agree.

| Tried | |
|---|---|
| Answered | the real and the decoy challenge of vaults made by `Vault.create`, compressed or not, last in the list, among nonsense |
| Refused | empty list; the other vault's challenge alone; the point with the other `y`; doubled; plus the generator; other random points; the identity; `x` past the prime; 0, 96, 98 bytes; hybrid form; **each bit** of the challenge turned |
| No point on both sides | the same nonsense as challenge and as `allowed`: refused |
| Other shares | members', ids 9 and 16, a member's share renamed to 6, a co-signer's renamed: each as the Rust |
| Errors of the partial | a share of zero, no place in the public shares, no share of `k` (refused after the partial is made and its nonce drawn, as in the Rust) |

First run of seed 1: answered 2,056; not a challenge 8,432; not a co-signer 432; the partial's errors 456. Five broken copies are of this check: no comparison, no check of the share, comparing `x` only,
answering for the first of `allowed` whatever was asked, and `k` looked for too early.

Other calls, each error of the Rust reached: `enrollPart` 6 kinds of answer, `enrollCosigner` 6 (parts of other seeds, ids, epochs, vaults, doubled, damaged; public shares written in 16 ways),
`openEnrollPart` 6, `verifyHoldsShare` 4. A share dealt by a setup (`has_dealt`) cannot be made yet: that `shareWithCosigner` keeps `dealt_k` is written but untested.

## `openEnrollPart` in two halves
`openEnrollPartBegin(ownKey, sealed)` gives the point for the device's key; `openEnrollPartFinish(ownKey, sealed, sharedSecret)` the part. Each checks its arguments as the Rust does; nothing is kept between.
- What the Rust refuses before it asks the key, `begin` refuses. An answer that is not 32 bytes, `finish` refuses with the Rust's words.
- **When the key itself fails** (the user cancels) there is no second call. The Rust then gives `deviceKey(reason: "device key: <reason>")`: the `VultiError` it caught, as text. The Swift must say the same.
- The shared `x` goes through the app's memory, as it does today when the callback returns it. New: the app could call `finish` with an `x` for something else. That does not open: "decryption failed".

## What is left in memory
`residue_cosign.c`, 53 patterns: `x`, `k` and signing root of a member and of the co-signer, three parts, the seed, the shared `x`, the nonce of a partial and a proof, scalars in four forms. Both back ends alike.
After each call, and after each of 8 refusals: one copy for each living object, off the stack, and nothing else. All ended: **0**.
- As first written the stack kept `x` and `k` (up to 5), parts (up to 5) and the proof's nonce (1, `blood/cosign`'s `prove_holds`). Now overwritten as in `emergency.md`.
- `keyShareFromBytes` left 1 to 4 copies of each scalar on the stack; it overwrites them now too (`key.md`).
- A list of parts is made at its full size and wiped in place before it is drained.

## For a cryptographer
1. **What joins the ports:** `cosign.blood` writes the check of `allowed` and puts the partial and `k_j` in one JSON; the comparison is `c384.same` on decoded points. That function is the one to read.
2. **What is held:** a co-signer's `KeyShare` until `objectEnd`. Parts, seeds, nonces and the shared `x` only within a call.
3. **A trap while a share is lent** (in all of enrolling, answering, proving) leaves `x`, `k` and the signing root in memory, unwiped, till the process ends; and on the dead stack a nonce, which with its proof gives the share.
4. The co-signer's four conditions (unlocked, nearby, showing Vulti, asker known) are the app's, as in the Rust.

## Owner
- A wrong share of `k` in a part shows only at the first unlock (the Rust says so).
- A co-signer whose share has no `k` makes a partial and throws it away before it is refused: harmless.
