# Decoy guards: nine functions begin with an early return

<!-- scope:begin -->
**What this is a proof of.**

- **Of:** A model written in `stage.py`. From the shipped source only the first statement of nine functions is read (`set_main`, `is_main` twice, `after_unlock`, `new_keys_boxed`, `repin_decoy`, `mirrored`, `share_box`, `decoy_made_own`): it must be `if s.decoy { return }` (or with `|| s.decoy_slot == 0`), checked by regular expression. `new_keys` must be the one call of `new_keys_boxed`. One statement may stand before the guard, in `set_main` alone and word for word: the removal of the home's marker `unopened` (ruling of 30 December).
- **Shows:** Those nine functions begin with that guard. In the model, a step in decoy mode is defined to leave the value as it was, so any number of such steps leaves it as it was.
- **Assumes:** That the session is rightly classified as a decoy, and that nothing after the first line and no other function touches the same data. The induction's hypothesis is already its conclusion for one step.
- **Does not show:** Isolation of the decoy from the real vault: not indistinguishability, not absence of other writes or reads, not information flow. `settle_boxes` and `new_key_in_decoy` run in a decoy session on purpose and are not under this check; that `main/alone.bin` comes out the same whichever was opened is a test (`alone_key_tests.blood`), not a proof.
<!-- scope:end -->

**One statement stands before a guard, by a ruling of 30 December.** Since 484cc674 `Stored.set_main` first removes the home's marker file `unopened`, for a decoy session as for any other, and then returns for a decoy. It reads nothing of the session, so it does the same whichever vault was opened; if only a real session removed it, the file still being there after an unlock would say that the decoy was opened. The stager accepts that statement word for word, first in `Stored.set_main` and nowhere else, and refuses a source without it, with it behind the guard, or with a statement that reads the session before the guard (`../../stagers.py` tries both copies on every run).

[Staging](stage.py) extracts the first branch of nine operations. It rejects a statement before the guard, changes to the expected early return, or divergence within a guard group.

| Model operation | Protected continuation |
| --- | --- |
| 0 | Stored.set_main writes main-vault metadata |
| 1–2 | Stored.is_main and beside.is_main read it |
| 3 | after_unlock updates pins |
| 4 | Stored.new_keys replaces shares |
| 5 | Stored.repin_decoy follows the companion slot |
| 6 | Open.mirrored opens the companion vault |

A u64 models one protected observation. A denied continuation preserves its old value. Passing the guard permits an arbitrary new value, even if later code would reject the operation. For reads the value can represent a caller's observation of parent information. The [contract](isolation_spec.blood) covers both values of the session flag, every slot handle and every operation byte. Operations 7–255 are explicit no-ops in this model.

[Induction](isolation.proof) shows that in this model, where a step in decoy mode is defined to keep the old value, every finite prefix starting in decoy mode and staying there keeps the initial observation, for any sequence of those operations, handles and proposals. The [certificate](../evidence/isolation.bproof) checks the projected guard policy and that induction. It assumes correct session classification and handle ownership, including that closing the rejected incoming share cannot invalidate a parent handle. There is no proof of the projection, the native calls or the absence of other information flows. This excludes session changes, parent-authorized mirroring, and the deliberate device-wide delete action.

## Verifier regression

The original contradiction tactic could not discharge the negation of true equaling itself without a separate equality hypothesis. The [producer patch](../toolchain/contradiction.patch) supplies a reflexivity witness only for definitionally equal sides. The stock checker validates the resulting term. As a negative control, substituting Bool.false for Bool.true throughout the history theorem leaves the ordinary session case open and emits no bundle.
