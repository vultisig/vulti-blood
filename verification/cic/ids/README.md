# Device ID admission

[Staging](stage.py) checks the exact Rust `group.rs::check_ids` at the shares harness revision and the same bitmap loop in nine Blood packages. Rust rejects zero or a duplicate later in the slice. Blood reserves zero and rejects a duplicate when it encounters the later occurrence. Both return BadDeviceId on rejection.

[Contracts](ids_spec.blood) cover the actual word, bit offset and mask expressions for every byte. [Theorems](ids.proof) establish unique word and offset pairs and reason about one chosen ID over arbitrary prefix lengths. A match sets membership permanently. A second match is rejected, zero starts reserved and a previously absent nonzero ID is admitted. This assumes that each bit update and lookup implements the modeled membership step. The proof does not connect array memory operations to that model or verify the Rust slice iterator.

The [producer change](../toolchain/mask-bound.patch) supplies the kernel-checked upper bound for a bitwise AND with a literal. Previously the arithmetic solver treated the masked value as unconstrained and reported 64 as a possible result of masking with 63. That was a verifier limitation. The [certificate](../evidence/ids.recheck) checks with the unmodified kernel.
