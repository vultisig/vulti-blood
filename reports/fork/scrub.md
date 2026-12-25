# scrub: wipes that actually remove secrets (Blood compiler fork)

## HANDOFF (work in progress)

**State in one line:** Part 2 (`@scrub` function attribute) is written end to end and its tests are written, but the compiler has NOT been rebuilt with the change and NO test has been run; Parts 1 and 3 are not started. **NOT COMMITTED:** the WIP commit was blocked by the session's permission layer, so all of it sits as uncommitted changes (30 modified files, new `compiler/llvm/llvm_scrub_tests.blood`, new folder `wip-scrub-handoff/`) in the `vulti/scrub` worktree. Wherever this file says "the WIP commit", read "the uncommitted worktree changes". Someone with the worktree must run `git add -A` and commit before it can travel; nothing was pushed.

Where things were on the original machine (none of this is needed, it only explains the paths in the notes):
- worktree: `blood-fork-wt/scrub`, branch `vulti/scrub`, cut from `dev` at 589866c1
- output folder (compiler binary, caches, std store): `blood-fork-wt/scrub-out`
- scratch (copies of the frost/xchacha/mlkem ports, probe host): a temp folder; the files worth keeping are copied into `wip-scrub-handoff/` in the worktree (delete that folder before anything goes upstream)

### Finished and verified (numbers I actually have)

- Baseline compiler builds from unmodified `dev` with the installed v0.0.22 toolchain (seed pin matches): `blood build --dev blood.drive.main -o <out>/blood-dev`, 3m22s.
- Baseline leak reproduced with a real memory probe (`wip-scrub-handoff/frost_probe.c` + `stackprobe.h`): after FROST `commit` returns, on a private stack painted 0xA5 the probe found **1 verbatim copy of the hiding nonce (1656 bytes below the probe frame) and 1 of the binding nonce (1624 bytes below)**; 7008 bytes of stack touched, 5242 non-zero left. Probe exit 1, as expected.
- Hand-written IR prototype (`wip-scrub-handoff/t.ll`) with Apple clang 21, arm64: a wrapper with `"zero-call-used-regs"="all"` zeroes x1–x17 and v0–v7, v16–v31 before `ret` and keeps x0. NOT zeroed: x18, and v8–v15 (callee-saved low halves). A volatile `llvm.memset` is lowered to a `bl` call (`bzero`/`memset`), so the frame wipe must be an inline loop of `store volatile i64 0`, not a memset (the callee's own frame would sit in the wiped region).
- `blood check` on `compiler/llvm/ir.blood compiler/llvm/body/function.blood compiler/codec/function.blood compiler/resolve/items_more.blood`: `ok: check`. This was run BEFORE the tests and the remaining files were written.
- Finding for Part 3: `BirOp.VolatileZero` is already emitted as `call void @llvm.memset.p0.i64(..., i1 true)` (volatile) in `compiler/llvm/llvm_rt_views.blood`; the `bzero` seen in disassembly is its lowering, not a dropped store. HChaCha20's "wipe wipes nothing" is because its state lives in registers, which is Part 2's job.

### Written but UNTESTED (all in the WIP commit)

Nothing below has been compiled into a compiler or run. Treat every test as unverified, including whether it parses.

`@scrub` plumbing, source to IR:
- resolve: `compiler/resolve/items_more.blood` (attr arm, no args, no repeats, rejected beside `@inline`, `@inline(always)`, `@inline(never)`, `@cold`), `compiler/resolve/items.blood` (rejected on `@intrinsic`); `DefFn.scrub` in `compiler/def.blood`.
- codec: `compiler/codec/function.blood` — `EXT_SCRUB = 16` in the fn-tail extension byte, new `priv struct FnTailExt` replacing a tuple; kept out of the interface projection.
- check: `header.inline_never = ... || func.scrub; header.scrub = func.scrub` in `compiler/check/stage.blood`, `check/service/layer.blood`, `check/types/traits/impl_ops.blood`; `FnHeader.scrub` in `compiler/cfg/cfg.blood`.
- BIR: `BirFunction.scrub` (`compiler/bir/types.blood`), `WIRE_VERSION` 31→32, `BIR_FN_COST` 103→104 (`compiler/bir/bir.blood`); copied through `cfg/emit_bir/blocks.blood`, `link/plan_unit.blood`, `bir/operands.blood`, `llvm/llvm_unit.blood`, `emit/inline_opt/rewrite.blood`, `query/stage/body/wire.blood`; compared in `emit/check_bir_rewrite/analysis.blood`.
- LLVM: `compiler/llvm/ir.blood` — `IrFnDef.scrub: FrameScrub`, `pub enum FrameScrub { Off, Wipe }`, `scrub_body_sym`, `DECL_STACKSAVE`, `push_ir_scrub_wrapper`; `compiler/llvm/body/function.blood` — `frame_scrub(f, target, cont, linkage)` (BodyGap on non-64-bit targets, continuation functions, `AvailableExternally`).
- gates: `llvm/llvm_unit_input/verify.blood` (scrub requires inline_never), `query/stage_unit.blood` (release verify), `emit/dev/routes.blood` (dev backend routes scrub fns to LLVM), `llvm/cont.blood` (no continuation split), `llvm/body/effects.blood` (memory class Impure).
- printer: `compiler/print/items/items.blood`.

Design: the body is emitted as `define internal fastcc RET @SYM.scrub(PARAMS, ptr %__scrub_low) noredzone ...` and stores `llvm.stacksave()` through `%__scrub_low` right after its entry allocas. The public symbol is a wrapper with the original signature, `noinline noredzone "zero-call-used-regs"="all"`: call the body, then an inline loop of `store volatile i64 0` from the body's stack pointer up to the wrapper's own, then `ret`.

Tests written, never run:
- `compiler/codec/tests/codec_function_tests.blood`: "@scrub round-trips in the extension byte and stays out of the interface projection"
- `compiler/resolve/items_more_tests.blood`: "items more accepts @scrub and refuses inline marks, @cold, repeats, arguments and intrinsics" (the exact diagnostic codes/texts asserted there are guesses to check against `items_more.blood`)
- `compiler/print/items_tests.blood`: `@scrub` prints and parses back
- `compiler/llvm/llvm_scrub_tests.blood` (new; picked up by the existing `compiler/llvm/*_tests.blood` glob, confirm no batch entry is needed): wrapper text; `frame_scrub` gaps; clang `-O3 -S` disassembly check that register zeroing sits between the last call and `ret`, result register kept; an end-to-end run on a painted private pthread stack at `-O0/-O2/-O3` where the plain definition must leave secret words and the `@scrub` one none.
- `compiler/bir/bir_ops_tests.blood`: wire pin 31→32. `compiler/bir/views_wire_tests.blood:1478` pins `BIR_FN_COST` and was NOT updated — expect it to fail until changed to 104.

Known likely breakage to look for first: other pinned wire/digest/drift tests (`compiler/drive/skill_drift_tests.blood` and similar), struct-literal sites that list every `BirFunction`/`DefFn`/`IrFnDef` field, the `frame_scrub` gap message strings asserted in the new test.

### Not started

- Part 1 (wipe the source of a move). Plan: reuse the frame scrub automatically for functions that own storage of a marked type, marker being a std type recognised in BIR (precedents: `STD_BOX_FIELD_RANGE` in `compiler/link/nominal.blood`, `STD_TAPE_NAME` in `compiler/link/link.blood`). "All linear types" was rejected as the trigger: about 270 linear types in the tree. Alternative: by-type alloca wipes at `ret` (`fn_allocas` in `compiler/llvm/body/fn_emit.blood`) or at take time (`push_ownership_load` in `compiler/llvm/glue/ownership.blood`).
- `volatile_zero` / `volatile_zero_slice` accepting `Copy` structs of named fields and arrays of them: the rule to relax is `sn_plain_elem_ok` / `ElemPolicy.Zeroable` in `compiler/check/sig/node/ty.blood`; the VM path (`compiler/eval/interp_seq.blood`) already handles copy non-linear structs. Padding bytes need a decision.
- Part 3: a test that the volatile stores survive `--opt 3 --lto full`.
- Docs (`skills/blood/references/language.md`, `docs/guide/perf.md`, `--help`/`blood guide`) for `@scrub`; the repo requires them in the same commit as the behaviour.
- Demonstrations on real ports (FROST `commit` with the fix; HChaCha20 with `@scrub`) and the speed cost on HChaCha20 and ML-KEM decapsulation. No numbers exist.
- `blood lint` on touched files; the upstream issue draft.

### Coverage statement to verify and then document (design intent, unproven)

Covered: the function's own frame including spill slots, saved-register area, outgoing-argument area and LLVM-inlined callees; the red zone (by `noredzone`); caller-saved GP and vector registers not carrying the result. Not covered: deeper frames of non-inlined callees (they need their own `@scrub`); callee-saved registers (restored by the epilogue; on arm64 v8–v15 low halves and x18 are not zeroed); trap/abort paths; x86 push-based argument temporaries; 32-bit and wasm targets (refused). `@scrub` implies never-inline, so there are no tail calls out of the wrapper past the wipe.

### Exact next steps

1. Rebuild with the change, using fresh cache/store folders because of the wire bump:
   `export BLOOD_CACHE_DIR=<out>/cache2 BLOOD_DB=<out>/store2; cd <worktree>; <out>/blood-dev build --dev blood.drive.main -o <out>/blood-dev2`
   (`<out>/blood-dev` is the baseline built by `~/.blood/bin/blood build --dev blood.drive.main -o <out>/blood-dev`). A rebuild was started at wind-down and stopped unfinished; its result is unknown.
2. `<out>/blood-dev2 check` on every touched file, then
   `<out>/blood-dev2 test compiler/llvm/llvm_scrub_tests.blood compiler/codec/tests/codec_function_tests.blood compiler/resolve/items_more_tests.blood compiler/print/items_tests.blood compiler/bir/bir_ops_tests.blood compiler/bir/views_wire_tests.blood`; fix pins.
3. Build a FROST copy with `@scrub` on `commit` and rerun the probe. For a package outside the repo: `unset BLOOD_DB; export BLOOD_STD_STORE=<out>/std-store BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1` after `<compiler> build --std-store <out>/std-store`; then `<compiler> build frost --release --emit staticlib --emit-header vf.h -o libvf_frost.a` and `cc -O1 frost_probe.c libvf_frost.a -lpthread`. New syntax cannot be used in std/compiler sources until the seed is repinned.
4. Docs, lint, split the WIP commit into small commits, then Parts 1 and 3.
