# Decoy guards over arbitrary histories

[Staging](stage.py) extracts the first branch of seven operations. It rejects a statement before the guard, changes to the expected early return, or divergence within a guard group.

| Model operation | Protected continuation |
| --- | --- |
| 0 | Stored.set_main writes main-vault metadata |
| 1–2 | Stored.is_main and beside.is_main read it |
| 3 | after_unlock updates pins |
| 4 | Stored.new_keys replaces shares |
| 5 | Stored.repin_decoy follows the companion slot |
| 6 | Open.mirrored opens the companion vault |

A u64 models one protected observation. A denied continuation preserves its old value. Passing the guard permits an arbitrary new value, even if later code would reject the operation. For reads the value can represent a caller's observation of parent information. The [contract](isolation_spec.blood) covers both values of the session flag, every slot handle and every operation byte. Operations 7–255 are explicit no-ops in this model.

[Induction](isolation.proof) proves that every finite prefix starting in decoy mode and staying there preserves the initial observation, for any sequence of those operations, handles and proposals. The [certificate](../evidence/isolation.bproof) checks the projected guard policy and that induction. It assumes correct session classification and handle ownership, including that closing the rejected incoming share cannot invalidate a parent handle. There is no proof of the projection, the native calls or the absence of other information flows. This excludes session changes, parent-authorized mirroring, and the deliberate device-wide delete action.

## Verifier regression

The original contradiction tactic could not discharge the negation of true equaling itself without a separate equality hypothesis. The [producer patch](../toolchain/contradiction.patch) supplies a reflexivity witness only for definitionally equal sides. The stock checker validates the resulting term. As a negative control, substituting Bool.false for Bool.true throughout the history theorem leaves the ordinary session case open and emits no bundle.
