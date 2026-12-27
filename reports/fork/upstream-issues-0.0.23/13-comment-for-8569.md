Comment on: #8569

A correction to the cause I gave. Another use of the mask is not what does it. The compares and the exact `bitmask()` have to be in different blocks, as here, where `lo` and `hi` are only taken after `if (lo | hi).bitmask() == 0 { return 0 }`. LLVM then carries a `<32 x i1>` into the later block, and NEON has no register for it. Without the `if`, the same masks are fine.

A form that costs less than the one I described: take each `<16 x i8>` chunk with the `shufflevector` first, then `(x & 1) << (i % 8)` on its bytes, then `addp`, with no `trunc` or `sext`. The example goes from 259 instructions to 129, without `umov`. A 32-lane mask that is fine today gets about 3 instructions longer.
