Title: A compile-time check that a function does not branch on or index with secret parameters
Labels: enhancement

**Problem**
Code meant to run in constant time is checked today by reading it, or after the fact with tools such as `tools/ctgrind`. Overflow-checked arithmetic on a secret adds a branch
that is easy to miss in review.

**Proposed behavior**
An attribute, for example `@constant_time`, that treats parameters as secret unless named public, and refuses a secret as a condition, an index, an operand of `/` or `%`, an
operand of checked arithmetic, or an argument to an unmarked function, with an explicit way to declassify. Mask-returning forms of `std.crypto.ct_eq` would fit it.
Not in 0.0.23 (f3fc22cb) or dev 20de4302.

**Alternatives**
Valgrind-based checks, which see only the paths that run. The two complement each other: a source check cannot see a branch the optimizer adds.
An implementation is commit bc97df0b on https://github.com/vultisig/blood/tree/vulti/all-0.0.23.
