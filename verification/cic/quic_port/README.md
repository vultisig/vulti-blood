# QUIC packet numbers: the decoder's adjustment branches on an arithmetic candidate, and the sender's width choice

<!-- scope:begin -->
**What this is a proof of.**

- **Of:** `recover1..4`: the last eleven lines of `decode_packet_number`, with its first lines replaced by an arithmetic candidate (the length check, the derivation of `expected`, the shift, the range check and the mask line are dropped). And `packet_number_len`, cut whole, against a hand-written contract. The original is upstream bquic; five files are pinned by SHA-256 and compared with a checkout only when `BQUIC_SRC` is set.
- **Shows:** Within the receiver's window the adjustment branches return the number. The sender's width has a half-window larger than the unacknowledged gap. Under the stated bounds the chosen width puts the number in the receiver's window.
- **Assumes:** `fitsN`: the number within half a window of `expected`. `matched`: `expected <= number` and the acknowledged number below `expected`; that is an assumption about the receiver's state, proved of no code. That the rewritten first lines equal the shipped ones (`../quic_align`, by reading).
- **Does not show:** `decode_packet_number` itself for any input, a round trip in one statement, behaviour under loss or reordering, byte encoding, header protection or the AEAD.
<!-- scope:end -->

The five complete source files in [bquic.json](bquic.json) match [deepso7/bquic at fe89e484](https://github.com/deepso7/bquic/tree/fe89e48440800beaf375b17074bf560dd1ab2761/pkg/bquic). During a build, stage.py checks the attributed revision and SHA-256 of each Vulti file. Set BQUIC_SRC to an absolute path to a checkout of that revision to check the originals too. The author reports that both trees were checked when producing this evidence; nothing stored records the comparison with upstream. The digest comparison establishes byte identity for those files only.

## Blood pCIC results

Two strict rechecks cover six total contracts, 191 verification conditions including 79 safety conditions, and no standalone theorems.

* **Sender, 91 conditions.** The unmodified [packet_number_len declaration](../../../blood/net/iroh/quic/packet_number.blood) selects a width whose half-window exceeds the gap from the last acknowledgement, or the gap from the initial position if there is no acknowledgement. Failure requires an invalid number, a non-prior acknowledgement or a gap too large for four bytes. The [ready caller](sender.blood) uses that contract to prove that whenever selection succeeds, the number lies inside the corresponding receiver interval below. This requires expected ≤ number and any acknowledged number < expected. The caller returns true on failed selection because no width is used. This adds a contract on a declaration also covered by [packet](../packet).
* **Receiver, 100 conditions.** For widths of 1, 2, 3 and 4 bytes let W = 2^(8 × width), H = W/2. For every 0 ≤ n < 2^62 and 0 ≤ expected ≤ 2^62 with expected − H < n ≤ expected + H (mathematical integers), reconstruction from n mod W returns Some(n). This includes both directions of rollover and chooses the larger number at the half-window tie. No recovery guarantee is made outside this interval.

[stage.py](stage.py) specializes the decoder after input validation and calculation of expected (zero initially, otherwise largest + 1). The four generated functions use the original adjustment branches and final range check verbatim. They set the truncated number to n mod W and express the initial candidate as floor(expected/W) × W + n mod W. This is a normalized proof of the decoder suffix. [quic_wire](../quic_wire) covers separate decoder bounds.

[Alignment.lean](Alignment.lean) separately proves the mask and OR calculation equals the arithmetic candidate for unsigned 64-bit inputs at all four widths. Lean 4.21 checked this bridge independently. A [separate Blood certificate](../quic_align/) now proves the corresponding mask equality at all four widths. Connecting the three results requires manual review of the staging and matching preconditions. None establishes that receiver state always meets the sender assumptions, especially under reordering.

## Reproduction

Run in this directory, with the producer and stock checker in PROVER_ROOT.

```sh
./run.sh "$PROVER_ROOT" ../../..
./run.sh "$PROVER_ROOT" ../../.. --replay
./alignment.sh
./test.sh ../../..
```

The first command regenerates both proofs against the locks and checks their named conclusions. Replay checks only the saved certificates. The last two checks are separate and accept LEAN and BLOOD_NET overrides respectively.

The two Blood runtime tests passed with 0.0.23. They exercise extracted production push_packet_number, read_header and decode_packet_number in memory. They check all one- and two-byte residues near rollover at both ends of the interval, first and terminal windows at all widths, header flags and payload offsets, invalid decoder inputs, and one shortened packet per valid header. These are 131,672 successful header reads plus the same count of shortened-field rejections. Tests provide finite evidence for actual byte operations. Packet layout metadata is supplied by the harness. Header protection, AEAD, TLS authentication and live transport are outside this suite.
