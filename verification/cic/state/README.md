# Vault state one-liners

<!-- scope:begin -->
**What this is a proof of.**

- **Of:** Twelve functions cut from the shipped source (`actlog`, `keys`, `vault`, `quick`, `cosign`, `ui_app`, and `later` from `mac/blood-ffi`). Four run against hand-written stand-in structs; the tie for those is that the field names occur somewhere in the source file.
- **Shows:** Each returns what its postcondition says. Six postconditions are generated from the Rust at 3f6bfc16; `Error.tag` is only shown to lie in 1..7.
- **Assumes:** Nothing beyond the argument types.
- **Does not show:** That error tags are distinct, or anything about how these predicates are used. `is_live` is compared across four copies; a fifth, `blood/sync/v_labels.blood`, is not.
<!-- scope:end -->

The [stager](stage.py) reads the Vulti checkout and creates a separate package per suite. The [evidence](evidence/) covers build43 at `b992abfd` using the experimental Blood prover at `fe71aaef`. Each function has a total contract over its input type. The five bundles contain 12 checked targets and 64 verification obligations. Four targets use projected structs. One callee, `cosign.is_cosigner`, also occurs in the parent `extra` suite.

| Bundle | Scope | Contract |
| --- | --- | --- |
| backup | `actlog/backup.lengths` | Across all pairs of unsigned 64-bit integers, return Malformed exactly when the public part exceeds 4096 bytes or the sealed part lies outside 64–268435456 bytes. Otherwise both 32-bit lengths equal the specified values, including the four-byte prefix. |
| policy | `vault/session.is_cosigner`, `mac/blood-ffi/sharing.later`, `vault/labels.is_control`, `quick/sites.inked` | Co-signer identifiers are exactly 6–15. Newer marks win, with the first flag preferred on equal timestamps when true and the other false. The caller passes inverted enable flags, so this gives priority to off. Control characters are C0 and C1 including DEL. Site bytes accepted by inked are exactly 33–126. |
| wide | `cosign/cosign.is_cosigner` and `ui_app/core/cosigners.valid_id` | Every unsigned 64-bit input is classified correctly before the narrowed ID can be accepted. The validator accepts exactly 6–15. Modular closure includes its actual callee. |
| keytags | `keys/keys.Error.tag` | All error variants, including the native error payload, return a nonzero tag in 1–7. No assertion about uniqueness or payload encoding. |
| projected | `Open.there`, `auto.opened`, `Soft.may`, `is_live` | A session is present exactly for a nonzero unlocked handle. The automatic sharing predicate additionally excludes decoys. Strict software key access requires either the job's own approval or kept approval. A live entry is neither deleted nor retired. |

The scalar and enum function bodies come from the selected source files, with namespaces adjusted. For the projected group the stager uses only fields the predicate reads. It checks consistency of four of the five copies of `is_live` (`blood/sync/v_labels.blood` is not compared) in vault, quick, passkey and device and proves the common predicate once. The projection itself relies on source inspection. It does not establish behavior of other fields, callers, concurrent state changes or the native keystore.

## Reproduction

Run `./run.sh /path/to/blood-prover-tree /path/to/vulti-checkout` from this directory. Use the parent bootstrap's source tree with its `prover` and `recheck` binaries. The default proves again against saved spec locks and invokes the standalone checker with explicit theorem names. Append `--replay` to recheck only the saved bundles. The maintainer option `--record` replaces evidence and specification locks and requires reviewing the contracts again.

The interim proof generator, source extraction, BIR lowering and trusted kernel remain assumptions. The compiler labels native emission unverified. No theorem covers full workflows such as deciding who may share, enforcing revocation, opening backups, persisting vaults, or issuing a valid handle. A [separate proof](../expiry/README.md) covers scan-code expiry with optional state. See [the implementation tests and finite models](../../state/README.md) for complementary checks.
