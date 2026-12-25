# trap-wipe: wipe registered secrets when a Blood program traps

## HANDOFF

Branch `vulti/trap-wipe` (from `dev` at `589866c1`), pushed, head `d1c39390`. The feature builds and
works end to end on Linux x86-64, in a library and in a program. What is unrun is listed below.
`wip-trap-wipe/` is gone from the branch: its draft is now a real test file and its probe became
the e2e test.

Commits after the WIP commit `ed13727`: `948de48` (std tests; `wipe_on_trap` signature fix),
`29a6a65` (`wipe_array_on_trap`), `613d75a` (compiler and e2e tests), `9275aca` (docs),
`85bbd4a` (two lint fixes in tests), `d1c3939` (`ir_judge_any_cc`).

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

This box has no clang 23. Tests that use the IR judge (`ir_judge_cc`) stop at `assert cc != ""` (`"" == ""`), on any
branch; the harness refuses clang 18 on purpose. They were therefore ALSO run from scratch copies
(not committed) of the branch and of unmodified `dev`, edited so the judge falls back to `clang-18`.
clang 18 can accept IR that 23 refuses, so this is not the official verdict.

Committed tree, installed 0.0.22:

| File | Passed |
|---|---|
| `std/rt/trap_wipe_tests.blood` + `std/crypto/secret_tests.blood` + `std/rt/slab_tests.blood` | 55/55 (one run) |
| the same three + `std/sync/mutex_tests.blood` with `BLOOD_RT_SCRUB=1 BLOOD_RT_NOCACHE=1` | 86 passed, 0 failed, 2 refused: the refusal below, and a VM-only test ("allocator checks require native execution") |
| `compiler/drive/trap_wipe_e2e_tests.blood` (cdylib + C host, final std) | 1/1 |
| `compiler/drive/skill_drift_tests.blood` | 22/23; "SKILL.md install snippet aborts safely on failure" fails, and fails on unmodified `dev` here too |
| `std/sync/mutex_tests.blood` | 32 passed, 1 refused ("Mutex.with accepts generic Eq and Storable bounds"); identical on unmodified `dev` |
| `compiler/llvm/llvm_trap_wipe_tests.blood` | 3/3 with clang 18, as committed |
| `compiler/llvm/llvm_traps_tests.blood` | 6/10; the other 4 need clang 23 (listed below) |
| `compiler/llvm/library_trap_firewall_tests.blood` | 6/7; the other 1 needs clang 23 (listed below) |
| `compiler/llvm/llvm_ir_verifier_tests.blood` (only gained the helper) | 3/33; the other 30 need clang 23, the same 30 on `dev` |

`blood check` on every touched `.blood` file: `ok: check`. `blood lint`: `ok: 0 lint findings` on the
new files, `secret.blood` and the trap-wipe tests. Over all touched files it also gives advice on
lines this branch did not write (in `llvm_rt_prelude`, `export_frame`, `mem`, `slab_tests`); left alone.

Every test this branch added passes here as committed. The two in `llvm_trap_wipe_tests.blood` that need
a compiler use the new `ir_judge_any_cc()`: the judge clang if there is one, else the `clang` on `PATH`.
With no clang on `PATH` they fail (checked: 1/3, `"" == ""`), they do not skip. `ir_judge_cc()` and every
test on `dev` that uses it are unchanged.

Existing tests in files this branch touched that cannot run here. Run as committed on the branch and on
unmodified `dev`: the same tests fail on both, each at `assert cc != ""` with `"" == ""`.

- `llvm_traps_tests.blood` (6/10 on both):
  - "TRAP_FLAG_FATAL strips bit 7 in __blood_rt_trap and skips @__blood_export_jmp across targets"
  - "Windows trap, blame, weak-hook, longjmp, and environ IR avoids dprintf/weak/_longjmp and compiles under clang"
  - "intern_anon_site and intern_anon_fn emit self-contained records, deduplicate, and decode live"
  - "utf8_boundary trap prints the boundary hint on stderr while other traps omit it"
- `library_trap_firewall_tests.blood` (6/7 on both):
  - "library callback firewall and recursive-trap guard execute live under clang"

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
| `llvm_traps` | 10/10 | 10/10 |

`llvm_traps` first gave 9/10: `error: use of undefined value '@__blood_trap_wipe'`. That test assembles
the Windows trap handlers alone and declares each runtime function they call by hand, so its fixture
needed the new `declare` (added in `613d75a`).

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

A program (`main` traps with a live `Secret`, exit code 101; an `LD_PRELOAD` `_exit` counts whole 32-byte
copies in the process's writable memory): stock 0.0.22 leaves 1, the branch compiler 0, same source.

### Unrun

1. The `llvm_*` tests under a real clang 23.
2. macOS, Windows and Linux arm64. wasm: only the emitter tests above, no trap-wipe run.
3. `std/rt/sync_tests.blood`, the objc and hot-reload build tests, and the full test suite.
4. A self-build by the branch compiler (stage 2), and any timing of the added cost.
5. The Rust xchacha harness.

Logs: `/home/user/wt/trap-wipe-out/`. The baseline worktree has been removed.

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
