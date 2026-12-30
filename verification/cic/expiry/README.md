# Scan request expiry

<!-- scope:begin -->
**What this is a proof of.**

- **Of:** `Model.looks_on`, cut from `blood/ui_app/core/scan_asks.blood`, run against two stand-in structs that keep one field.
- **Shows:** An existing request is shown until one second before it expires.
- **Assumes:** `now` and the expiry time far enough below the `u64` maximum that the additions do not wrap.
- **Does not show:** That callers keep the clock or the request in that range, or anything about how a request is made or answered.
<!-- scope:end -->

The [contract](expiry_spec.blood) targets [Model.looks_on](../../../blood/ui_app/core/scan_asks.blood#L75). When there is no local request the predicate is false. For a request created at time `at`, the predicate is true exactly when `now < at + 119`. This expresses the final one-second cutoff within the 120-second request lifetime. It also describes what happens when the clock moves backward, without assuming monotonic time.

The result is conditional on `now < 2^64 − 1` and, for an existing request, `at ≤ 2^64 − 121`. These bounds leave space for both additions. The proof does not show that callers enforce the bounds. The staged source preserves the constant and the entire predicate. The record types project only `Model.mine` and `Mine.at`. This does not verify the camera, consent, delivery or lock transitions, and the predicate may apply to an end message.

The [proof script](expiry.proof) rewrites the option discriminator in both return goals and the overflow premise. Blood at `fe71aaef` checked four obligations for build43 at `b992abfd`, including both arithmetic guards. The certificate covers the interim BIR proof translation. Native code generation remains trusted.

Use `./run.sh /path/to/blood-prover-tree /path/to/vulti-checkout` to restage the source, prove against the stored specification lock and recheck the named theorem. Append `--replay` for the stored certificate alone. Maintainers can explicitly replace reviewed evidence with `--record`.
