# Threshold unlock: a model of the early exits of `combine`

<!-- scope:begin -->
**What this is a proof of.**

- **Of:** Three Boolean functions written in `stage.py`. No code is cut from the source. The tie: eight guard lines must occur in this order inside `combine` in the three unlock files.
- **Shows:** In the model, a prefix of partials is accepted only if every earlier one was, and acceptance at the threshold needs enough partials and a passed ID check.
- **Assumes:** That `combine` is the model. ID validity, membership and both proof checks are free Booleans. Replacing the second proof check by the first in the source would not be noticed.
- **Does not show:** Anything about `check_ids`, the proofs of the partials or the interpolation.
<!-- scope:end -->

[Staging](stage.py) requires the guards and prefix selection in the three unlock combine functions to occur in order. It models the count and ID gate, the per-partial gate and the short-circuit accumulation of failures. The [contracts](gates_spec.blood) quantify over every u8 threshold, u64 supplied count, u32 epoch pair and Boolean outcome of the opaque checks.

The [inductive proofs](threshold.proof) show that a successful prefix requires all earlier prefixes to have succeeded. At the threshold this implies enough supplied partials and a successful ID check. At every included position it requires the current epoch, membership and both proof checks. No condition is imposed on unused trailing partials. Zero is included in the model and yields an empty prefix. Callers are responsible for establishing a valid threshold.

These are projected admission rules. ID uniqueness, group arithmetic, proof verification, caller setup and the link from the actual loop to the model remain assumptions or separate obligations. See the [implementation tests](../../recovery/README.md) for unlock and backup recovery on real fixtures.
