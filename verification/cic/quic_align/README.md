# QUIC alignment in Blood

For all pairs of unsigned 64-bit values and each packet number width (8, 16, 24 and 32 bits), the masked candidate equals floor(expected / W) × W + number mod W, where W is two raised to that width. [Staging](stage.py) checks the [bquic source pins](../quic_port/bquic.json), extracts the candidate expression, folds the constant complement and represents truncation with the low mask. [Two lemmas](align.proof) establish high-bit selection. Four generated proofs connect the bit operations to division and remainder.

This proves the arithmetic substitution used by the [decoder suffix](../quic_port/) in a separate Blood certificate. The stager, width specialization and connection between the certificates require review. No byte parser or header protection runs in this projection. The independent Lean check in that directory covers the UInt64 formulation.

Run ./run.sh PRODUCER VULTI_BLOOD to rebuild or append --replay to recheck the saved certificate.
