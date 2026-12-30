# Do the ports hit upstream's miscompiles 4872 and 5140?

2026-12-26, Linux x86-64, 4 cores. Blood 0.0.22 as installed
(#22a8a91f, store vintage #97d9c993) and the fork `vulti/all` b15c6dbe, built
here. No port was changed. Nothing here ships and no cryptographer has reviewed
any of it.

## Answer

- **4872 is real in our compiler and touches no port.** The reproducer gives
  wrong numbers on 0.0.22, on both back ends, at every level tried. But 0.0.22
  rewrites **0 loops in the 50 packages that build** (101,923 functions), and
  makes none of the pass's other change either.
- **The fork does not have 4872.** Its base 589866c contains the fix; the
  reproducer is right in all six builds.
- **5140 is in both compilers and touches no port.** It needs checked
  arithmetic on vectors. The ports have none: 0 such operations in the IR of
  the 50 packages for arm64 (stock), and 0 in the 49 the fork built.
- **Not run:** arm64 code. qemu is not on this machine and downloads were not
  allowed, so 5140 is shown by reading code, not by running it.
- **Found on the way:** the fork refuses `blood/code_import`, which stock
  0.0.22 accepts. 0.0.23 contains the fork's base, so expect the same there.
  See "Moving to 0.0.23".

## 4872: what it is

Fix: upstream 217226bc (24 Dec), in v0.0.23 (f3fc22cb) and in 589866c. In
0.0.21 and 0.0.22, by its message. The issue text could not be read: the GitHub
API is closed to this session for that repository. This is from the commit, its
tests and the source.

A pass before LLVM looks for `while i < n { let j = i + 1; while j < n { ..
s[i] .. s[j] .. } i += 1 }` and

1. **rewrites the outer bound** to `i < n - 1`, since the last round does
   nothing. `i` then stops at `n - 1`. If a loop further out grows `n` and goes
   on **without setting `i` again**, the last index is done twice. This is the
   bug;
2. tells LLVM that `s[i]` and `s[j]` do not overlap.

It runs whatever the back end and the optimisation level. A `for` loop sets its
index at each start, so only `while` with an index declared further out can go
wrong.

## The reproducer, run

`checks/miscompile/repro`: upstream's three test programs word for word.
`--dev`, `--release --opt 0` and `--release`, each with
`BLOOD_DEV_CC` and `BLOOD_RELEASE_CC` at `libllvm` and at `clang`; the six
outputs are the same per compiler.

Stock 0.0.22:

    array, index carried: 30 20 30 40 want 10 20 30 40 false
    Vec, index carried: 4.0 want 2 false
    array, index reset: 30 20 30 40 want 30 20 30 40 true

Fork b15c6dbe:

    array, index carried: 10 20 30 40 want 10 20 30 40 true
    Vec, index carried: 2.0 want 2 true
    array, index reset: 30 20 30 40 want 30 20 30 40 true

## The ports

### What the compiler did

The pass leaves marks in the IR that Blood hands to LLVM: `%trm_N = usub.sat(n,
1)` for the bound, `blood.tri.*` for the overlap promise. `emit_all.sh` writes
that IR for every package as its release library, std's functions included;
`scan_ir.py` counts the marks.

| IR | Packages | Functions | Bounds rewritten | Overlap promises |
|---|---|---|---|---|
| stock, x86-64 | 50 | 101,923 | 0 | 0 |
| stock, arm64 | 50 | 101,847 | 0 | 0 |
| fork, arm64 | 49 | 102,733 | 0 | 0 |
| control: the reproducer, stock | 1 | 867 | 3 of 3 | 3 of 3 loops |
| control: a pair loop planted in a copy of frost, stock | 1 | 1,085 | 1 of 1 | 1 of 1 loop |
| the same copy, fork | 1 | 1,129 | 0 | 0 |

No marks means the pass changed nothing in these libraries. So the earlier
results on 0.0.22 are not put in doubt by 4872, whatever their inputs were.

**Not built, so not in the table:** `cryp` and `helpers/relay` (no exports;
`cryp` is copied into the modules that use it), `picture/tools`, `usage/tools`,
and four of the five `ui_*` packages (missing locks or workspace). The source scan
below covers them: no loop of the pass's shape.

### The loops in the source

`scan_src.py` reads 717 distinct files and 6,710 loops. **248 sites** have an
inner start or bound that depends on the outer index, 28 of them in test files.
Every one with file and line is in `checks/miscompile/sites.txt`. It is a text
scan and can miss odd forms; the IR count above does not depend on it.

| Class | Sites | Outside tests |
|---|---|---|
| the pass's shape: `j` from `i + 1`, same bound | 3 | 3 |
| other direct dependence | 181 | 157 |
| through a local (`let start = ..`) | 64 | 60 |

- **None carries its index from round to round** (0 of 248 by the scan).
- **The three of the pass's shape** are all in `blood/picture_key/read.blood`.
  By reading the pass, it refuses line 308 (`find_lattice`) because the body
  calls and pushes, 1029 (`solve`, pivot) because it only reads, and 1037
  (`solve`, elimination) because it holds a third loop.
- **Arithmetic:** NTTs are `mlkem/field.blood:81,113`,
  `mldsa/field.blood:97,128` and their copies; the inner loop goes from `start`
  to `start + len`. The `mont.blood` files of P-256 and P-384 and FROST's field
  and scalar files have no such nested loop. FROST's `lagrange` (frost.blood:275)
  is one loop. Insertion sorts: `frost.blood:196`, `sshroot/frost.blood:180`.

### Do the harnesses exercise them?

`reach.py` follows the calls in each library's IR from the site to the exports
and looks for those exports in the harnesses; per site in
`checks/miscompile/reach.txt`. Of the 218 sites outside tests and `ui_*`:

- **195 are reached from an export that a harness names.** This shows a path
  of calls. It does not show that the inputs went through the loop: I
  measured no coverage.
- **23 are in no library**, so nothing that could ship runs them: the one-lane
  samplers of ML-DSA (used by tests only), vault3's unused ML-DSA signing and
  hint code, `picture_key`'s gallery, a word list, a probe program.
- **0 are in a library but out of a harness's reach.**

The harnesses themselves were **not rerun**: their crates are not on this machine
and downloads were not allowed. Their 0 mismatches are the earlier reports'.

### The three pair-shaped loops against the Rust

`checks/miscompile/pair-sites` runs them through the library's own exports
(`homog`, `lattices`) against the Rust reference kept in `harness/picture_key`,
bit for bit. The reference names `sha2` and `zeroize`; stand-ins replace them.
The one for `sha2` panics if used, so no result rests on it.

| Library | Homographies: cases, mismatches | Pictures: cases, mismatches |
|---|---|---|
| built-in back end | 100,000 (75,035 solved), 0 | 300, 0 |
| clang | 100,000 (75,035 solved), 0 | 300, 0 |
| broken: line 1029 to 7 | 2,755 mismatches | 0 |
| broken: line 1037 to 7 | 75,707 mismatches | 0 |
| broken: line 308 from `i + 2` | 0 | 164 mismatches |

All 300 pictures gave more than one lattice. One seed. The peaks (`autocorr`)
agree too, 300 of 300.

Blood's own tests, `--release`, stock: mldsa 18 of 18, pqid 9, mlkem 19, frost
17, sshroot 17, health 28; 0 failed.

## 5140

Fix: 1b649af7 (24 Dec), in v0.0.23, **not in 589866c, so not in the fork**. On
arm64 with LLVM before 23.1.1, checked `+`, `-`, `*` on `simd` integers may
test the bits of the result instead of the overflow flags: `255 + 1` passes and
`1 + 2` traps. The fault is LLVM's.

- **Both our back ends do it** (built-in LLVM 20, clang 18). A checked
  `simd<u8, 32>` addition planted in a copy of xchacha compiles for arm64 to
  `add`, `and` with a constant, `addv`, `tst`: the sum itself is tested and no
  overflow is compared. Read, not run.
- **The ports do not use it.** Their only vector arithmetic is ChaCha's
  `simd<u32, 4>`, under `@overflow(wrap)`. Checked vector operations in the
  IR: 0 in 101,847 functions (stock) and 0 in 102,733 (fork). The control was
  found, 1 of 1, on both compilers.
- **The finished arm64 code, stock, built-in back end,** 44 libraries, 51,822
  functions: 53 places read a vector as bits. 50 have a comparison just
  before, as correct code does. I read the other 3: `item.json_len` counts bits,
  and `login_page`'s `random`, there twice, has its comparison a little
  further up. For five libraries this used copies without the link lines.
- **Rule until the compilers have the fix:** no checked arithmetic on `simd`
  integers in code that is built for arm64.

## Moving to 0.0.23

Not downloaded and not built. From the release notes at the tag; the separate
`UPGRADE.md` is a release asset and was not read. Decision 20, which came during
this work, covers fetching it.

**Neither bug is a reason to hurry:** no port is touched by either.

- **Downloads:** `blood-0.0.23-linux-x86_64.tar.gz` (SHA-256 `22bc7b48..`) and
  `-macos-arm64` (`f211878a..`), from the project's GitHub releases. Sizes are not
  in the notes.
- **Source that must change:** `blood/code_import/code_import.blood:767` and
  `:815`. The fork says `view_escapes`: "`db` holds a view of local `info` past
  its scope" (and `json`, of `otp`). Whether 0.0.22 was wrong to accept it or the
  newer check is too strict, I did not find out. The other 49 packages build on the fork. 50 commits
  lie between its base and the tag; those are untried.
- **Pins:** `BLOOD_VERSION`, which build scripts compare and stop on.
- **Notes that touch us:** stores move out of `.blood/`; the oldest pin a
  checkout may have is 0.0.23; iOS needs 17.4; an uncaught error in `main` prints
  its type only; relative rpaths are refused (`ui_scout` names
  rpath: look there).
- **The fork:** move the eight branches over those 50 commits and build its std
  again. It gains 5140's fix. Its own checks (scrub, mask branches, dropped wipes)
  count for the new tip only after a rerun.
- **To rerun, since every library changes:** every differential run on both back
  ends, vectors and ACVP, broken copies, Blood's tests, stack residue,
  constant time and the jump counts, arm64, speed, the Mac slice.

## Limits

- One machine, one build of each compiler; x86-64 code run, arm64 read.
- "0 rewritten" speaks of this pass only, not of other compiler bugs.
- The release libraries were scanned, not `--dev` or the test programs; by the
  source, no test file has a loop of the pass's shape.
- The fork was cloned from its public repository, beside the upstream clone:
  its compiler was not on this machine. Nothing was posted upstream.

## To repeat

    cd checks/miscompile                      # OUT: a new folder each time
    repro/run.sh OUT [BLOOD]                  # the reproducer, 6 s
    emit_all.sh OUT [TARGET] [BLOOD]          # the IR, about 1 min; fork 3 min
    python3 -I scan_ir.py OUT
    plant.sh OUT [TARGET] [BLOOD]             # the controls
    python3 -I scan_src.py ../.. > sites.txt
    python3 -I reach.py ../.. OUT sites.txt   # OUT from emit_all.sh, x86-64
    arm64_code.sh OUT [PACKAGE...]            # about 2 min
    pair-sites/run.sh OUT                     # 85 s

For the fork: `BLOOD_STD_STORE` as in `reports/fork/cloud-status.md`. Do not run
two of these at once on the same packages: two builds in one folder stop each
other ("superseded").
