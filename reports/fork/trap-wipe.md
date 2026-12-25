# trap-wipe: wipe registered secrets when a Blood program traps

## HANDOFF (paused, machine given to vulti/scrub)

Branch `vulti/trap-wipe` (from `dev` at `589866c1`), pushed, head `9275aca`. The feature builds and
works end to end on Linux x86-64. What is left is confirmation, listed under "Unrun".
`wip-trap-wipe/` is gone from the branch: its draft is now a real test file and its probe became
the e2e test.

Commits after the WIP commit `ed13727`: `948de48` (std tests; `wipe_on_trap` signature fix),
`29a6a65` (`wipe_array_on_trap`), `613d75a` (compiler and e2e tests), `9275aca` (docs).

### Builds

- Installed 0.0.22 builds the branch compiler: `ok: built blood.drive.main` (about 6.5 min, 6+ GB).
  Built from the WIP commit plus test/doc edits; later commits change std, tests and docs only.
- That compiler seals a std store from the current std (exit 0) and builds the packages below.

### Fixed on the way

- `wipe_on_trap` refused a block that assigns a caller's local (`block_expand` ... "callback escape
  ceiling"); its `from { body }` annotation is dropped.
- No way to use a `[u8; 32]` key inside the block: added `wipe_array_on_trap`.
- Emitter code needed no change after the WIP commit; clang 18 accepted its IR as written.

### Tests

This box has no clang 23. Tests that use the IR judge stop at `assert cc != ""` (`"" == ""`), on any
branch; the harness refuses clang 18 on purpose. They were therefore ALSO run from scratch copies
(not committed) of the branch and of unmodified `dev`, edited so the judge falls back to `clang-18`.
clang 18 can accept IR that 23 refuses, so this is not the official verdict.

Committed tree, installed 0.0.22:

| File | Passed |
|---|---|
| `std/rt/trap_wipe_tests.blood` + `std/crypto/secret_tests.blood` + `std/rt/slab_tests.blood` | 55/55 (one run; final std) |
| `compiler/drive/trap_wipe_e2e_tests.blood` (cdylib + C host) | 1/1 (before `wipe_array_on_trap` was added) |
| `compiler/drive/skill_drift_tests.blood` | 22/23; "SKILL.md install snippet aborts safely on failure" fails, and fails on unmodified `dev` here too |
| `std/sync/mutex_tests.blood` | 32 passed, 1 refused (`block_expand` in "Mutex.with accepts generic Eq and Storable bounds"); NOT compared with `dev` |
| `compiler/llvm/llvm_trap_wipe_tests.blood` | 0/2: no clang 23. Since split into 3 so the text asserts can run without a judge; the split file is unrun in the committed tree |

`compiler/llvm`, scratch copies with clang 18 (passed/total):

| File | Branch | `dev` |
|---|---|---|
| `llvm_trap_wipe` | 3/3 | - |
| `llvm_hot_unwind` | 4/4 | 4/4 |
| `llvm_mutex_unwind` | 3/3 | 3/3 |
| `llvm_unit_unwind` | 12/12 | 12/12 |
| `stack_cap_unwind` | 3/3 | 3/3 |
| `cdylib_trap_abi` | 13/13 | 13/13 |
| `library_trap_firewall` | 7/7 | 7/7 |
| `llvm_unit_rt` | 23/23 | 23/23 |
| `llvm_unit_rt_primitives` | 23/23 | 23/23 |
| `llvm_rt_sigs` | 31/31 | 31/31 |
| `llvm_preamble` | 34/34 | 34/34 |
| `crash_trace` | 14/14 | 14/14 |
| `llvm_wasm_rt` | 14/15 | 14/15 (same error on both: `RangeError: Maximum call stack size exceeded.` from `bun`) |
| `llvm_traps` | 9/10 | 10/10 |

The `llvm_traps` failure is caused by this branch: `error: use of undefined value
'@__blood_trap_wipe'`. The test assembles the Windows trap handlers alone and declares by hand each
runtime function they call. `613d75a` adds the missing `declare`; that fix has NOT been run.

Expectations changed because the emitted text changed on purpose: the exact trap-handler texts in
`llvm_traps_tests.blood` and `library_trap_firewall_tests.blood` gain the `__blood_trap_wipe(i64 0)`
call; `slab_tests.blood` gains the new lock and TLS slots. No assertion was removed.

`tools/kaizen-check --strict`: every line `ok` or `warn` (docs drift, size caps, `_exit` cap).

### Demonstration

Probe cdylib + C host: scoped trap `code=4`, region zero; nested trap, outer and inner zero while the
already closed region keeps its bytes; `Secret` trap, heap slot zero.

xchacha port (scratch copy; a bounds trap injected in `seal` once the subkey exists; release cdylib).
A second process counts whole 32-byte copies in all writable memory of the C host (10 regions,
376 KiB) right after the call returns. A control run in which the host holds the key finds 1.

| Build | after a normal seal: key / subkey | after a trapped seal: key / subkey |
|---|---|---|
| stock 0.0.22, port as is | 0 / 0 | 1 / 1 |
| branch compiler, port as is | 0 / 0 | 1 / 1 |
| branch compiler, `wipe_array_on_trap` around `k` and `subkey` | 0 / 0 | 0 / 0 |

So a port gets nothing until it opts in. The scan finds whole copies only, not partial ones,
registers or key schedules, and used a C host, not the Rust harness.

### Unrun

1. `llvm_traps_tests.blood` with the added `declare` (clang 18 scratch copy, then committed tree).
2. `llvm_trap_wipe_tests.blood` as split, and `library_trap_firewall_tests.blood` as edited, in the
   committed tree (without clang 23 only their judge-free tests can pass).
3. `trap_wipe_e2e_tests.blood` and `skill_drift_tests.blood` again on the final tree.
4. `blood lint` on the touched files (never run), and `blood check` on the final tree (last `ok: check`
   covered `secret.blood` and the four new or changed test files, before `29a6a65`).
5. `mutex_tests.blood` on `dev`, to settle the refusal above.
6. A real program (not library) trap: a scan at `_exit` is prepared, not run. That path is so far
   proved only by the emitted text and by the C fixture calling `__blood_trap_wipe(0)`.
7. Everything `llvm_*` under a real clang 23; `BLOOD_RT_SCRUB=1 BLOOD_RT_NOCACHE=1`; macOS.

Items 1-4 are `batchE.sh` and item 6 is `batchF.sh` in
`/tmp/claude-0/s/624822273889/scratchpad/trap-wipe/`; run each as `/home/user/wt/heavy.sh bash <file>`.
Both were stopped while waiting for the lock and ran nothing. Logs: `/home/user/wt/trap-wipe-out/`.
Baseline worktree: `/home/user/wt/trap-wipe-base` (detached at `589866c1`).

## Design (as implemented)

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
- Two scoped forms: `wipe_on_trap` hands the block a `mut [u8]`; `wipe_array_on_trap` hands it the
  `[u8; N]` (12, 16, 32, 48, 64) itself, because a slice cannot go to a `[u8; 32]` parameter and naming
  the array inside a `wipe_on_trap` block is refused (`call_aliases`). `std.Copy` keeps growable
  buffers out of the array form.
- No new intrinsic / `@lang` item / syntax: std and compiler must still build with the 0.0.22
  seed.
- Cost when nothing is registered: one TLS load + branch in `__blood_export_leave`; one
  null-anchor check on the trap path.

Known limitations / unsoundness (by design; not each one is pinned by a test):
- `Secret<Vec<u8>>` / `Secret<Bytes>`: only the header is zeroed, not the heap buffer.
- Only the trapping thread's regions are wiped (a library trap leaves other threads running).
- False positive: a secret created inside a call that later traps is zeroed even if it was
  already handed to another long-lived owner.
- Registers, spills and copies the optimizer made are not covered.
- Crash signals (SIGSEGV, SIGBUS) do not wipe; wasm/freestanding runtime paths not covered.
- Anchor (40 B) is leaked per thread that ever registered; allocation failure of an anchor or
  node silently leaves the region unregistered.
- `Secret<T>` grows by 8 bytes and one 40-byte host allocation.
- Continuation frames (`std/rt/cont.blood`) that move between threads were not considered or tested.
- `__blood_rt_trap`'s `bad:` exit (an invalid trap code) still calls `_exit(101)` without wiping.
- `std.rt` is not visible to packages outside the repo, so a package cannot read the linked count.
- The wipe path takes a spin lock: a trap raised while the same thread holds that lock (only
  possible inside the few instructions of link/unlink, which cannot trap) would deadlock.

## Draft upstream issue

Not written.
