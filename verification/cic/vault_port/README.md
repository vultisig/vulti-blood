# Emergency key rules: one copied predicate, extracted length arithmetic, hand projections

<!-- scope:begin -->
**What this is a proof of.**

- **Of:** `is_white_space` (whole, from `blood/emergency/emergency.blood`); the count step and threshold of `long_enough`; three length guards. And `char_step`, `policy`, `ui_check`, `open_error`, `hidden_error`: written by hand. Constants and a 25-value table come from the Rust; six files are pinned by SHA-256.
- **Shows:** `is_white_space` is true on exactly the 25 listed code points. The count step skips continuation bytes. The threshold is 8. The projections return the stated codes.
- **Assumes:** `step.history`: both sequences obey the same step rule (the Rust side is a hand model of counting characters) on the same bytes. `spare_bytes`: one of the four valid shapes. Authentication, normalization and scalar validity are flags shared by both sides.
- **Does not show:** That Blood `trim` equals Rust's (tested by `compare.py`, 3,336,192 cases, not proved), key derivation, the AEAD, or that the Swift and Blood screens agree on real text.
<!-- scope:end -->

These checks compare Vulti at `3f6bfc16e1a3f8523e2858d2e237a0acfd4f8ab8`
with the Blood core, Mac bridge and UI. [Staging](stage.py) validates
the emergency harness pin, [six source hashes](sources.sha256), and
ordered fragments from both ports. The four bundles contain eleven
total contracts, 164 goals including sixteen safety obligations, and one
additional named theorem.

## Unicode and the minimum length

[The oracle](oracle.py) compiles the pinned Rust function
`passphrase_bytes` with its constant and a minimal result type. It checks
all 1,112,064 Unicode scalar values at the beginning, end and interior of
a string containing seven additional ASCII characters. It also checks
that the current Rust whitespace table is exactly the 25 values used in
the specification. A table change fails the rebuild.

* `vault_space` copies Blood's complete `is_white_space` declaration.
  Its pCIC proof checks the predicate for every u32, including all valid
  Unicode scalars. The proof uses the rejection-path technique from
  [pairtext](../pairtext/stage.py).
* `vault_phrase` extracts the count update and final comparison from
  `long_enough`. A [kernel lemma](byte.proof) proves the mask identity
  over all 256 byte values. The step leaves the count unchanged exactly
  for bytes 128–191 and increments for every other byte. The counter must
  have room for one more byte. A separate contract checks the minimum of
  eight against the Rust constant. An induction shows that two sequences obeying the same step rule on the same bytes stay equal; the Rust side of the rule is a hand model.

The Rust count is translated as counting non-continuation bytes of a
valid UTF-8 string. The kernel does not establish UTF-8 validity, Rust
iterator semantics, matching trim boundaries, or the native loop's
execution. The [native comparison](compare.py) additionally ran
unmodified Blood `trim` and `long_enough` against the Rust decisions on
all 3,336,192 threshold cases. [Results](compare.log) cover those inputs
only and compare acceptance, without checking key derivation or secret
material. The fixtures are generated strings.

## Sealing

`vault_seal` checks the order of validation at the Mac bridge and the
upstream Rust FFI. The normalization inputs use zero for failure and
positive labels for equal normalized names. Both FFI policies treat two
normalization failures as equal. Both UI policies require successful
normalization of both names. UI agreement assumes a common trimmed count.
Swift uses grapheme clusters, and since ea3c3234 so does the Blood UI
(`ui_app/core/keys.blood`, `problem`); both cores count Unicode scalars. The
separate UI result does not imply agreement on arbitrary Unicode strings.

The code-request contract calls the proved policy function and then checks
the extracted one-device code guard on an arbitrary spare byte slice.
The results distinguish success (0), too short (1), equal names (2), an
incorrect device ID or spare shape (3), and a missing PQ scalar or failed
encryption (4). Short-circuiting protects the first-byte read. The
projection assumes valid FFI inputs, adequate output space, an available
share handle, successful randomness, and common primitive outcomes.
Production Blood can report unavailable randomness where Rust can panic.

## Opening

`vault_opening` uses the four version and length combinations from Rust
as a precondition on arbitrary decoded byte slices. It extracts the
Blood ciphertext subtraction and version branch. After removing the
header, authentication tag and primary body, versions 3 and 5 have no
spare, version 4 has 113 remaining bytes and version 6 has 145. This
extends the [key admission checks](../key_port/README.md). A separate
contract partitions each in-range body offset into the epoch, two scalar
fields or optional signing root, rejecting body lengths other than 84
or 116. It does not prove the scalar decoding itself.

The projected error paths distinguish malformed text or body (1) from
a failed authenticated opening reported as wrong passphrase (2). A
picture-key failure is reclassified as EpochMismatch (3) for an owned
share and NotAPair (4) for a spare carried by a code. The scalar validity,
nonzero root, authentication and share-match decisions are shared inputs.
The compiler, native ABI, allocation, memory wiping, timing, primitive
correctness and the manual control-flow translation are outside the proof.

## Reproduction

Run from the repository root with the parent suite's mask-capable producer.
VULTI_RUST names the upstream Git checkout. Rust is located using RUSTC, PATH or ~/.cargo/bin/rustc.

```sh
verification/cic/vault_port/run.sh "$producer" .
verification/cic/vault_port/run.sh "$producer" . --replay
python3 verification/cic/vault_port/compare.py .
```

The first command rebuilds with source checks, verifies locked specs, and
strictly rechecks the named results. Replay checks the saved bundles
alone. The native check also requires Blood on PATH. Use `--record` only
to regenerate reviewed proof evidence.
