# Blood ports: speed is part of "done"

From the owner, 2026-12-25 (typed to the coordinating session): "Don't accept
slow modules. Ask for optimisations to target rust speed or better."
Recorded as decision 13 in `reports/decisions.md`.

**The bar.** Every public operation of every port takes no longer than the
real Rust (ratio Blood/Rust <= 1.00), measured on the same machine, release
builds, the machine otherwise quiet, median of repeated runs, with the
benchmark the module's harness already has. A module with an operation over
1.00 is not done: its report says "SLOW" in the State line until it is fixed
or the reason is proven.

**What may change.** Only how the port computes, never what:
- No primitive, format, derivation, nonce, parameter, key handling or random
  generation changes; same bytes out, same random bytes consumed in the same
  order, same refusals. Rerun the full differential (both seeds), the pins and
  every broken copy after each optimisation: 0 mismatches, all still caught.
- Constant time is not for sale. After each optimisation reread the optimized
  machine code and rerun the taint check. A table of precomputed points or
  constants is allowed only with a lookup that does not depend on a secret
  (scan-all-and-select, or public indices only). No secret-dependent branch,
  index, division or early exit, even where the Rust has none to compare.
- Wipes stay as they are (decision 11); an optimisation may not add copies of
  secrets. Measure residue again and report the change.
- No new dependencies. No hand-written assembly or CPU-specific intrinsics
  without the owner; say what they would gain. Do not make the default build
  require newer CPUs than it does now.
- Shared code (`blood/p256`, `p384`, `frost`, `mlkem`, `mldsa`, `keys`,
  `xchacha`, `shares`, `sjson`) is optimised in its own folder by its owner
  session and resynced into copies with `sync-copies.sh`; do not optimise a
  copy. Ask the coordinator who owns it.
- If the compiler is the cause (missed inlining, bounds checks, copies of big
  values, no vectorisation), prove it with a minimal file and the emitted
  code, write it into `reports/fork/` as a case for the fork session, and
  still look for a source-level form that is fast today.

**How.** Profile first (perf or callgrind): name the functions that hold the
time and compare with what the Rust crate does there (windowed/comb scalar
multiplication, precomputed base-point tables, lazy reduction, batched
inversion, avoiding copies and allocations, hashing in place). One
optimisation per commit, with before and after numbers in the message.

**Report.** In `reports/crypto/<name>.md`, a section "Speed against Rust":
a table of every public operation with Rust time, Blood time before, Blood
time after, ratio; what was done; what is still over 1.00 and exactly why;
and that the differential, broken copies, constant-time read and residue were
rerun after the last change, with counts. Numbers on a loaded 4-core cloud
machine are noisy: state the load and repeat a ratio near 1.00.

**Which compiler back end (added 09:52 UTC).** The fork session found that on
Linux the recipes in `reports/fork/read-optimized-code.md` show clang's
output, while release builds use Blood's built-in LLVM unless
`BLOOD_RELEASE_CC=clang` is set. So for every speed number and every
constant-time read, state which back end produced the code that was measured
or read, and check both where they differ: a result for one is not a result
for the other.

**Benchmarks stay out of the measured library (added 10:33 UTC).** The
sshroot session found that putting a benchmark's exported function into the
package changed inlining and left one more copy of each nonce on the stack.
Keep benchmark exports in a library of their own (as `harness/sshroot` now
does), and measure residue and read machine code on the library without them.

**How residue is counted (added 10:35 UTC).** The passkey session found that
"longest run of key bytes in a row" can mislead: one variant left only 8 in a
row but all 32 bytes of the key. Report, for each secret: whole copies, the
longest run, and the number of different bytes of it found in all, as
`harness/passkey`'s `secrets residue` now does. Residue moves with any nearby
change of code, so remeasure it after every resync and every optimisation.

**Nanosecond rows: check the bench before the port (added 11:00 UTC).** The
actlog session's two "slow" rows (1.31 and 1.10) were its benchmark: Blood's
timing loop sat in one very large function that kept its running count in
memory, which cost more than the call. With the same small loop on both sides
they are 0.90 and 0.93. Give each timed operation a small loop function of its
own, written alike on both sides.

**Build the Rust side as Vulti ships it (added 11:43 UTC).** The sjson session
measured with link-time optimisation off and reported every row at or under
serde_json; with it on, as the workspace's release profile has it, two rows
were over 1.00. Every "Speed against Rust" table must say how the Rust was
built, and the ratio that counts is against the release profile of
`vultisig/vulti`'s Cargo.toml (lto, codegen-units, opt-level as there).
Tables measured otherwise are to be rerun, or labelled.

## "Both back ends" must be proved, not labelled (2026-12-25 14:10 UTC)

Found by the older-modules session, traced from an empty cache on Blood 0.0.22, linux-x64:
`BLOOD_RELEASE_CC=clang` has **no effect** on `blood build --release --emit cdylib`. A cdylib is always
compiled by clang-18 with `-flto=thin`; the two files are byte-identical. Only `--emit staticlib` uses
the built-in LLVM by default and clang with the variable.

- A report that says "both back ends" from two cdylibs measured the clang build twice; the built-in
  back end was not tested. Counts and speeds stand; the labels do not.
- Check: `sha256sum` the two libraries. Equal means one back end.
- Every report states, per result, the emit kind and the hash of each library it ran.
- The built-in back end is tested from the static archive.
- This also bears on residue and constant-time results, which depend on the back end.
