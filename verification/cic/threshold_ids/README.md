# Device-ID check: a bitmap model and a written statement of Rust's rule accept the same lists

<!-- scope:begin -->
**What this is a proof of.**

- **Of:** Nine theorems over two formulas written for the proof: a fold that sets and tests bits (the Blood scan) and "nonzero and different from every later entry" (Rust's rule). And three small contracts: the threshold gate of `combine`, the test-and-set lines of `check_ids` with the array word as a parameter, and one read. `unlock.rs` and `group.rs::check_ids` are pinned as text; nine Blood copies must be the same text.
- **Shows:** The two formulas accept exactly the same lists. The gate is `threshold <= len`; the test and the update have the stated result.
- **Assumes:** That the fold is what the loop over the four words does and the formula is what Rust's `contains` does. The two sides are different formulas and no hypothesis is the conclusion.
- **Does not show:** That the shipped `check_ids` equals Rust's: that rests on reading and on a recorded native run on 131,328 lists (`evidence/compare.log`). Nothing after the ID check: epochs, proofs, interpolation.
<!-- scope:end -->

For **every sequence of byte IDs, threshold and supplied count**, a bitmap model of the Blood scan and a written statement of Rust's suffix rule, both made for the proof, accept exactly the same prefixes. Admission requires enough supplied partials and no zero or repeated ID among the first threshold entries. Neither check constrains IDs beyond that prefix. A threshold of zero passes this gate with an empty prefix. This says nothing about whether later unlock operations succeed.

## Evidence

[Three total Blood contracts](evidence/threshold_ids.log) discharge six goals, including the bound on reading an ID. The `enough` and `take_id` projections observe each partial only through its ID and replace the public share object by its threshold. `probe` extracts the real AND test and OR assignment on a selected word, representing failure as false with the original word.

[Nine hand theorems](evidence/threshold_ids.recheck) check the full ID admission model in Blood pCIC.

* [Bit identities](ids.proof) prove that 1 shifted by the low six bits selects exactly that bit, the bucket index is below four for any byte, and the initial words are equivalent to inserting zero into an empty bitmap. A masked word equals zero precisely when its selected bit is clear. An OR update at the selected bucket sets a queried bit exactly when the inserted ID matches the query, preserving previous hits.
* [The prefix induction](scan.proof) calculates the queried word by replaying the OR updates for that bucket. It proves that a probe succeeds exactly when the ID is nonzero and absent from every earlier position. The [generator](generate.py) expands these definitions into the saved proof, with byte-for-byte agreement checked during staging.
* `equivalence` compares the conjunction of all successful probes to Rust's rule that each ID must be nonzero and distinct from every later ID in the prefix. The proof goes both ways by swapping the order of the pair of positions. The bitmap is computed even for hypothetical prefixes after a failing probe. Such prefixes cannot pass the conjunction.

The induction uses actual natural-number AND, OR, powers and bit observations. It requires no assumed set-membership transition. The [companion ID contracts](../ids/) check the machine-width word, offset and mask expressions. The mapping from mutable array storage, iteration and vector collection to this functional scan is trusted. The checker verifies the staged expressions and mathematical model separately. It does not check compiled instructions, iterator internals, subsequent point operations or setup policy.

## Source pins and native comparison

[Staging](stage.py) checks [group.rs](https://github.com/vultisig/vulti/blob/3f6bfc16e1a3f8523e2858d2e237a0acfd4f8ab8/crates/vulti-core/src/group.rs) and [unlock.rs](https://github.com/vultisig/vulti/blob/3f6bfc16e1a3f8523e2858d2e237a0acfd4f8ab8/crates/vulti-core/src/unlock.rs#L117-L134) at commit `3f6bfc16e1a3f8523e2858d2e237a0acfd4f8ab8` using the shares and unlock harness pins. It checks the [bitmap loop](../../../blood/shares/error.blood#L49) in nine packages and the [combine prefix](../../../blood/unlock/unlock_p384.blood#L72) in five functions across unlock, sync and vault.

[The native check](compare.py) compiled the original Rust check_ids function with local type aliases and its error variant. It compared the actual shares package function to every Rust outcome. [All 131,328 matched](evidence/compare.log) across all 65,536 ordered byte pairs and every ascending prefix from empty to 1 through 255, both alone and with each possible byte appended.

Use the [parent proof tools](../run.sh) from the checkout. Rebuild and native comparison require Git access to the pinned object through `VULTI_RUST`, defaulting to `$HOME/Dev/Vulti/vulti`. Replay checks the saved bundle alone.

```sh
verification/cic/threshold_ids/run.sh "$BLOOD_BUILD_ROOT" .
verification/cic/threshold_ids/run.sh "$BLOOD_BUILD_ROOT" . --replay
python3 verification/cic/threshold_ids/compare.py
```
