# QUIC packet-number candidate: mask-and-OR equals divide-and-remainder at four widths

<!-- scope:begin -->
**What this is a proof of.**

- **Of:** Four functions built by the stager from one line of `blood/net/iroh/quic/packet_number.blood`, with the complement and shift folded to constants in Python and the truncated number replaced by a mask. The specification is the arithmetic form.
- **Shows:** For all 64-bit inputs and the four window sizes, `(expected & (2^64 - W)) | (number & (W - 1))` equals `(expected / W) * W + number % W`.
- **Assumes:** That the constant is what `~(window - 1)` gives; the complement, subtraction and shift never reach the prover. A separate Lean file covers them (recorded log, not run here).
- **Does not show:** Anything about `decode_packet_number` as a whole, byte parsing or header protection.
<!-- scope:end -->

For all pairs of unsigned 64-bit values and each packet number width (8, 16, 24 and 32 bits), the masked candidate equals floor(expected / W) × W + number mod W, where W is two raised to that width. [Staging](stage.py) checks the [bquic source pins](../quic_port/bquic.json), extracts the candidate expression, folds the constant complement and represents truncation with the low mask. [Two lemmas](align.proof) establish high-bit selection. Four generated proofs connect the bit operations to division and remainder.

This proves, for the four constants computed by the stager, the equality that the [decoder suffix](../quic_port/) proof substitutes; the complement and shift that produce those constants in the shipped line are not in this certificate. The stager, width specialization and connection between the certificates require review. No byte parser or header protection runs in this projection. The independent Lean check in that directory covers the UInt64 formulation.

Run ./run.sh PRODUCER VULTI_BLOOD to rebuild or append --replay to recheck the saved certificate.
