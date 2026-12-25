# trap-wipe: wipe registered secrets when a Blood program traps

## HANDOFF (work in progress)

Stopped mid-task for a handoff. **The feature is written but has never been run end to end.**
Nothing below is proven beyond "it type-checks" except where a test count is given.

Branch `vulti/trap-wipe` (from `dev` at `589866c1`) of the Blood fork; one WIP commit; not pushed.
A copy of this section is committed in the branch as `wip-trap-wipe/HANDOFF.md`.

### Finished and tested

- Nothing is fully finished. The only executed results:
  - `blood check` on all six touched source files with the stage0 compiler: `ok: check`
    (last run right before the WIP commit, covers the final text of every file).
  - `blood test std/crypto/secret_tests.blood` with the modified `std` (run before the
    compiler-side changes existed): `picked=14 executed=14 passed=14 failed=0`. This shows
    `Secret<T>` still behaves on the non-trapping path with registration in place; it does not
    exercise a trap.

### Written but untested

- `std/rt/trap_wipe.blood` (new): per-thread registry. Circular doubly-linked list of 5-word
  nodes `{next, prev, addr, len, depth}` through a never-freed heap anchor held in `RtTls`
  word 44; global u32 spin lock at root offset 452 (`ROOT_TRAP_WIPE_LOCK`, `std/rt/mem.blood`);
  `RtTls` word 45 = "this thread linked something inside an export frame". API:
  `trap_wipe_enter/leave` (scoped, stack node), `trap_wipe_node_new/node_for_slot/node_free`
  (heap node, for `Secret`), `trap_wipe_linked()` (test helper). All skip under the BIR VM.
- `std/crypto/secret.blood`: `Secret<T>` gains a private `guard: u64` and registers its slot in
  `new/init_with/from_mut`, unregisters in `wipe/wipe_with`. New
  `std.crypto.wipe_on_trap(mut bytes) { b => ... }` for byte regions (the opt-in for key types
  that are not held in a `Secret`).
- `compiler/llvm/runtime/trap_wipe.blood` (new): emits `@__blood_trap_wipe(i64 %depth)` (walk
  from newest, stop at first node tagged with a shallower export depth, volatile `memset`,
  unlink) and `@__blood_trap_wipe_retag(i64 %depth)`.
- `compiler/llvm/runtime/export_frame.blood`: frame pop calls `__blood_trap_wipe(depth)` after
  `__blood_scope_unwind`; `__blood_export_leave` loads TLS word 45 and, if set, retags
  survivors to depth-1 (so a secret that outlives its call is not wiped by a later call's trap).
- `compiler/llvm/llvm_rt_prelude.blood`: `__blood_trap_wipe(0)` (wipe all) before every
  `_exit(101)` trap exit (retrap exit and the two die sites).
- **The emitted IR has never been compiled by clang or executed.** The stage1 compiler build
  containing these changes was started and then stopped for the wind-down (it had not finished
  after ~10 min on a loaded machine; stage0 took 3m21s earlier).
- `wip-trap-wipe/llvm_trap_wipe_tests.blood.draft`: draft of the compiler-side test file
  (emitted-text asserts for Library/Program mode, clang judge, and a C fixture that unwinds
  real export frames: nested frames, non-trapping path leaves nothing linked, survivor of an
  earlier call, two threads, cross-thread unlink). Never compiled. It is deliberately outside
  `compiler/` with a `.draft` suffix so it cannot break the build.
- `wip-trap-wipe/probe-lib/`: manual end-to-end probe (Blood cdylib package with `tw_scoped`,
  `tw_nested`, `tw_secret`, `tw_linked` exports + `host.c` that dlopens it, reads
  `blood_last_trap_code()` and scans the regions). `host.c` compiles; the package was never
  built.

### Not started

- std-side tests (`std/rt/trap_wipe_tests.blood`: link/unlink counts, `Secret` create+wipe
  leaves 0 linked, `wipe_on_trap` return and `fails` paths leave 0 linked).
- End-to-end test in the repo (cdylib + C host, runnable on macOS; pattern:
  `compiler/drive/all_first_failure_e2e_tests.blood`, `compiler/drive/build_tests.blood`).
- Running the existing tests that may assert the exact text I changed (export leave / pop /
  trap handler tails): `compiler/llvm/llvm_mutex_unwind_tests.blood` and the other
  `compiler/llvm/*unwind*`, `*hot*`, `*cdylib*`, `*unit_rt*` tests. Expect some to need new
  expectations.
- `blood lint` on touched paths.
- Docs in the same commit as behaviour: `skills/blood/SKILL.md` ("`defer` runs on structured
  exits, not traps"), `skills/blood/references/traps.md`, `docs/guide/ffi.md`, the frame doc
  in `compiler/llvm/llvm_crash_unwind.blood` (TLS words 44/45); then `skill_drift_tests`.
- The xchacha demonstration (copy the port + Rust harness, wrap key copy `k` in `vx_seal` and
  `subkey` in `xchacha.seal` with `std.crypto.wipe_on_trap`, inject a trap after `split()`,
  build a staticlib with the new compiler and with stock 0.0.22, scan from Rust). Nothing done.
- Splitting the WIP commit into small commits; draft upstream issue.

### Exact next steps

1. Build stage1 and its std store (commands below). If clang rejects `rt.ll`, the bug is in
   `compiler/llvm/runtime/trap_wipe.blood` or the `%tw*` names added to `depth_drop` in
   `export_frame.blood` (check for SSA name clashes with the surrounding `%md*` values, and
   that `%mdp`/`%mdw` are in scope where `trap_wipe_leave_ir()` is spliced).
2. Build and run `wip-trap-wipe/probe-lib` as a cdylib. Expected output: scoped trap → region
   zero, code != 0, linked 0; nested trap → outer and inner zero, `done` still 0x11; secret
   trap → slot zero; every `linked=0`.
3. Move the draft to `compiler/llvm/llvm_trap_wipe_tests.blood`, fix until it passes, add the
   std tests and the e2e test, run the affected existing tests, lint, docs.
4. xchacha demo, then finish this report.

### Rebuild / rerun

`W` = checkout of branch `vulti/trap-wipe`; `O` = any empty directory outside it (absolute
path, no `..`). Installed toolchain is Blood 0.0.22 (the repo's seed pin) at `~/.blood/bin/blood`.

```
cd $W && ~/.blood/bin/blood load --stage-only .          # 11 s; writes .blood/ (gitignored)
~/.blood/bin/blood build --dev blood.drive.main -o $O/blood-stage0     # ~3.5 min
export BLOOD_CACHE_DIR=$O/cache      # else stage0/stage1 use ~/.cache/blood
$O/blood-stage0 build --dev blood.drive.main -o $O/blood-dev           # stage1, has the feature
$O/blood-dev build --std-store $O/std-store                            # std for use outside the repo
# inside the repo (uses the checkout's std):
$O/blood-dev check <files>;  $O/blood-dev test std/crypto/secret_tests.blood
# outside the repo (probe, xchacha):
cd wip-trap-wipe/probe-lib && BLOOD_STD_STORE=$O/std-store $O/blood-dev build tw --emit cdylib -o libtw.dylib
cc -std=c11 host.c -o host && ./host ./libtw.dylib
```
(The probe build line is unverified; flags follow the xchacha port's
`blood build xchacha --release --emit staticlib --emit-header ... -o lib.a`.)

On the original machine: worktree `/Users/dev/Dev/Vulti/blood-fork-wt/trap-wipe`, outputs
`/Users/dev/Dev/Vulti/blood-fork-wt/trap-wipe-out` (`blood-stage0` built from *unmodified* dev,
`std-store0` from unmodified std; no `blood-dev`).

### Known failing tests

None known, because almost none were run. Treat the exact-text runtime tests as likely to fail.

### Side effects to know about

- One early `blood check` (before `BLOOD_CACHE_DIR` was set) wrote a workspace store into
  `~/.cache/blood` on the original machine. Not cleaned up.

## Design (as implemented, unproven)

Traps do not unwind: in a program they end in `_exit(101)`; in a library they `longjmp` to the
export firewall after `__blood_export_unwind` pops frames. No unwind tables exist, so "run
defers on trap" would need a new landing-pad mechanism in every function; rejected as far
larger than a registry. The registry mirrors the existing held-mutex unwind protocol (std
constants read by a compiler-emitted IR walk).

Choices and rejected alternatives:
- Depth tag per node + retag on normal leave, instead of growing the export frame
  (`EXPORT_FRAME_WORDS` is deliberately fixed) or a global epoch (loses nested precision).
- One global spin lock instead of TLS-only lists, because a `Secret` can be wiped on a
  different thread than the one that created it.
- No new intrinsic / `@lang` item / syntax: std and compiler must still build with the 0.0.22
  seed.
- Cost when nothing is registered: one TLS load + branch in `__blood_export_leave`; one
  null-anchor check on the trap path.

Known limitations / unsoundness (by design, to be confirmed by tests):
- `Secret<Vec<u8>>` / `Secret<Bytes>`: only the header is zeroed, not the heap buffer.
- Only the trapping thread's regions are wiped (a library trap leaves other threads running).
- False positive: a secret created inside a call that later traps is zeroed even if it was
  already handed to another long-lived owner.
- Registers, spills and copies the optimizer made are not covered.
- Crash signals (SIGSEGV, SIGBUS) do not wipe; wasm/freestanding runtime paths not covered.
- Anchor (40 B) is leaked per thread that ever registered; allocation failure of an anchor or
  node silently leaves the region unregistered.
- `Secret<T>` grows by 8 bytes and one 40-byte host allocation.
- The wipe path takes a spin lock: a trap raised while the same thread holds that lock (only
  possible inside the few instructions of link/unlink, which cannot trap) would deadlock.

## Draft upstream issue

Not written; do after the feature is proven.
