# ct-test: a constant-time check of compiled code for `blood test`

## HANDOFF (work in progress)

Stopped during design, on a wind-down order. **No compiler code is written.** The branch
`vulti/ct-test` (fork of anomalyco/blood, from `dev` at 589866c1) holds only a copy of this
file (`HANDOFF-ct-test.md`, one WIP commit, not pushed). Nothing below is tested except where
a measurement is given.

### Finished and measured (2026-12-25, Apple silicon, macOS, Apple clang 21, Blood seed 0.0.22)

- The worktree's compiler builds from `dev` with the installed 0.0.22 seed: 1 min 26 s wall
  (`blood build --dev blood.drive.main -o OUT/blood-dev`). No reset to `v0.0.22` needed.
- A dev-built compiler has no standard library outside the checkout: every outside package
  fails with `unbound_name: Vec / Option / std.crypto ...`. Fix: build a std store once and
  point at it (73 s): `blood-dev build --std-store OUT/std-store`, then
  `BLOOD_STD_STORE=OUT/std-store`. With it, copies of the five ports (p256, mldsa, mlkem,
  frost, xchacha) all pass `blood-dev check .` unchanged.
- Optimised IR of a port can be had today without any compiler change, for an executable:
  give the package an `entry:` and a `main`, then
  `blood-dev build --release --emit ir -o DIR` (35 shards for an ML-KEM probe, 9 s), then per
  shard `clang $(sed -n 's/^cflags: //p' DIR/MANIFEST.txt) -S -emit-llvm NNNN-x.ll -o x.opt.ll`
  (0.4 s for the 211 KB ML-KEM shard, 6,546 lines out). The manifest's flags were
  `-O3 -mcpu=apple-m1 -ffp-contract=off ... --target=arm64-apple-macosx15.0`.
- This machine has no libLLVM the compiler looks for (only Homebrew `llvm@22`; the search
  list wants `llvm@23` or `llvm`), so objects go through a `clang` child. No `llvm-objdump`,
  no `wasm-ld`.

### Facts found that shape the design

- Upstream already has two constant-time checks, both outside `blood test` and Linux x86-64
  only: `tools/ctgrind` (Valgrind, with a C shim `blood_ctgrind_poison/unpoison`) and
  `tools/binsec`. `tools/ctgrind/README.md` says poisoned `open`, ECDSA signing and EC
  multiplication cannot join its fail-closed set until "declassification hooks" exist in
  `std/crypto`. A check that needs no Valgrind, runs on every target and brings those hooks
  is the gap to fill; say so in the upstream issue.
- The sibling `secret-lint` branch (uncommitted when read) uses `@constant_time(public: [..])`
  on functions and the names `std.crypto.classify`, `std.crypto.declassify`,
  `std.crypto.declassify_slice`, `std.crypto.declassify_view`. It had not yet added them to
  `std`. Use the same names for the test-side markers.
- Optimised IR as clang prints it: named struct types survive
  (`%S_f175... = type { [25 x i64], i64, i64, i8, i8 }` is the SHAKE state: secret words next
  to public counters), allocas are typed (`alloca %S_...`, `alloca [32 x i8]`), a variable
  index keeps its array type (`getelementptr inbounds nuw [256 x i16], ptr %p, i64 0, i64 %i`)
  in 211 of 739 cases and is `getelementptr i8, ptr, i64 %i` otherwise, `black_box` is
  `call i64 asm sideeffect "", "=r,0,~{memory}"`, slices are passed as `%x_ptr` and `%x_len`,
  code is heavily vectorised (`shufflevector`, `<64 x i16>` stores). Symbols read
  `@"blood$mlkem_mlkem.differ$<hash>"`.
- `--emit ir` with `--symbols` gave **no** `!dbg` in the shard (0 matches). Source lines for
  reports need debug locations in the IR; find how `--symbols` reaches the emitter
  (`compiler/emit/symbols_dwarf_tests.blood`, `compiler/llvm/inline_line_tests.blood`) first.

### Design chosen (not implemented)

Option (a), a static taint check on post-optimisation LLVM IR text, written in Blood.
Reasons: only a post-optimiser view sees the P-256 case (the branch was made by LLVM, so a
taint mode in the BIR VM cannot); an IR interpreter or instrumenting pass was judged too
large; Valgrind-style checks exist upstream already and are not portable. (c) not started.

1. **Getting the IR**: per shard, the same `clang` command that builds the object, with
   `-S -emit-llvm`. Under `--ct` force the clang route so what is checked is what is compiled.
   On a libLLVM host the in-process pipeline would need `LLVMPrintModuleToString` after
   `LLVMRunPasses` (binding list in `compiler/emit/libllvm.blood`); untestable on this machine.
2. **Reader** (`compiler/ct/`, new batch in `compiler/package.blood`): line-oriented, one
   instruction per line (`switch` spans lines). Generic rule: result is tainted if any `%`
   operand is. Structure only for `br`, `switch`, `indirectbr`, `select`, `load`, `store`,
   `getelementptr`, `call`/`invoke`, `phi`, `alloca`, `ret`, `udiv/sdiv/urem/srem`,
   `cmpxchg`/`atomicrmw`, the `llvm.mem*` intrinsics; type table for struct layouts.
3. **Memory**: abstract objects (alloca, global, allocation call site). A pointer is a set of
   (object, lo, hi). Constant GEP adds; a variable index widens to the array named by the GEP
   type, else to the array of the object's layout that holds the offset, else to the whole
   object. Taint per object is a set of byte intervals, never removed (not flow-sensitive);
   pointers stored in an object are one set per object. This keeps `pos` public beside a
   secret sponge state.
4. **Calls**: analysed in the caller's context, keyed by (function, argument taints and
   pointer sets), results memoised; whole analysis repeated until memory and summaries stop
   changing. Cross-shard by symbol name (runtime `rt.ll` included). Modelled externals:
   `memcpy/memmove/memset/bzero`, allocators. Any other external or indirect call that a
   secret reaches is reported; `memcmp/bcmp` on secrets reported.
5. **Reported**: `br`/`switch` on a tainted condition, load or store through a tainted
   address, `udiv/sdiv/urem/srem` (and `fdiv/frem`) on tainted operands, tainted length to
   `mem*`. Counted but not failed: `select` on a tainted condition (the backend may lower it
   to a branch; on arm64 it is `csel`).
6. **Markers** in `std/crypto`: `classify` (opaque call, result or buffer becomes secret),
   `declassify*` (opaque call, result treated as a separate public copy; this is what makes a
   memory model without program order workable). Identity at run time.
7. **Surface**: `blood test --ct` implies `--release` and native; after the normal run, each
   selected test body is a root; a finding fails that test with function, instruction and
   source line. Flag goes in `VERB_SPECS` (`compiler/drive/cli_parse.blood`, next to
   `--guard`/`--asan`), help text and docs in the same commit.

Known limits to state in the final report: paths are all considered (no run needed), so
false positives come from the memory model (array of structs mixing secret and public
fields is one interval; a buffer public first and secret later stays secret); unsound where
a pointer has no known object (result of an unmodelled call, `inttoptr`), and for whatever
instruction selection adds after IR (select to branch, switch lowering, libcalls for
division on targets without it). No assembly scan was designed beyond that count.

### Not started

Everything in code: reader, analysis, std markers, `--ct` flag and runner hook, tests, docs,
the five acceptance demonstrations, the second target (watchos-arm64 or wasm32), the timing
harness (c), the upstream issue text.

### Next steps, in order

1. Read `compiler/drive/test_run/exec/run.blood` (2,655 lines) and `exec/cohort.blood` to
   find where a test cohort's shards go to the C compiler, and `compiler/emit/emit_ir*.blood`
   for the manifest/flags; decide whether `--ct` reuses the emit-ir path with a test entry.
2. Get `!dbg` into the IR (see above).
3. Write the reader and analysis with IR-text fixtures as tests (no clang needed), then the
   three injected leaks (table lookup by secret, early-exit compare, `%` on a secret).
4. Markers in `std/crypto`, then the flag and runner hook.
5. Acceptance on copies of the ports: recreate the buggy P-256 `lt` by deleting
   `@inline(never)` and `.black_box()` from `lt` in `p256/mont.blood` (lines 95-104 of the
   0.0.22 port); ML-DSA with `@overflow(wrap)` removed from the hint-count sum; ML-KEM
   decapsulation needs `declassify` on `differ(...) == 0` in `check_dk`; FROST sign,
   HChaCha20.

### Rebuild

`W` = a worktree of the fork on `vulti/ct-test`, `O` = a folder outside it.

```sh
cd $W
BLOOD_DB=$W/.blood/store blood load --stage-only .          # installed 0.0.22
BLOOD_DB=$W/.blood/store blood build --dev blood.drive.main -o $O/blood-dev
export BLOOD_CACHE_DIR=$O/cache BLOOD_DB=$O/store            # dev compiler from here on
$O/blood-dev load --stage-only .
$O/blood-dev build --std-store $O/std-store                  # needed for outside packages
# in a copy of a port (unset BLOOD_DB there):
BLOOD_STD_STORE=$O/std-store $O/blood-dev check .
```

No failing tests are known because none were written or run.
