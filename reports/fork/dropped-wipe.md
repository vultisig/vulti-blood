# A wipe helper whose call is deleted (`--release`)

Reproduced on 2026-12-25 on Linux x86-64 with stock Blood 0.0.22. First reported by the emergency
port (`blood/emergency/emergency.blood`, `overwrite`).

**What happens.** A function that only fills a local array and calls `std.mem.volatile_zero` on it
stays in the program's IR, but the optimised code never calls it. No wipe runs, and nothing warns.

**Whose doing.** LLVM's, not a Blood pass.

- Blood's IR for the release build still has the call, a *volatile* `llvm.memset`, and no attribute
  saying the helper has no effect.
- Of the passes in `opt -O3` (LLVM 18.1.3), `PostOrderFunctionAttrs` marks the helper
  `memory(none)`, and `EarlyCSE` then deletes the call.
- A few lines of IR with no Blood in them show the same thing (`dropped-wipe/volatile-memset.ll`).
  LLVM gets a volatile *store* right: it keeps that call. It ignores `volatile` on a `memset` of the
  function's own stack.

| Helper (each `@inline(never)`) | Called in `--dev` | Called in `--release` |
|---|---|---|
| `volatile_zero` on a local array | yes | **no** |
| `volatile_zero_slice` on a local array | yes | **no** |
| the emergency port's workaround (returns a byte through `black_box`) | yes | yes |
| `volatile_zero` written directly in the exported function | (no helper) | the wipe stays |

**What it means for the ports.** Only a helper with no other effect is at risk. A wipe in the
function that uses the secret stays. A helper that wipes memory its *caller* passes in is not this
case: that write is visible outside it. The ports were not searched for further cases.

**The rule: when stock Blood deletes a wipe.** All three must hold, in a release build:

1. the wipe is `volatile_zero` or `volatile_zero_slice` on the function's **own** memory;
2. the function has no other effect: it returns nothing its caller keeps, and writes nothing of its caller's;
3. LLVM sees the function's body and the call **in the same unit**.

The third is why `unlock` lost it on Ed25519 only (cce5faf, reproduced on the commit before). Blood
splits a release into units. `overwrite_stack` landed in the same one as the Ed25519 code and is deleted
there. P-256 and P-384 are in units that only declare it, so LLVM cannot know it does nothing, and
the calls stay. **They stay by luck**: another function in the package can move the split. With
`--lto full` all three curves lose it.

**Fix in the compiler: `vulti/keep-wipes` (65ed2f1d).** An empty side-effecting `asm` that takes the pointer
now follows every `volatile_zero`. One line in `compiler/llvm/llvm_rt_views.blood`; std is unchanged.

| Release build | Stock | With the fix |
|---|---|---|
| `wipe_plain`, `wipe_slice` called | no, no | yes, yes |
| `unlock`: `overwrite_stack` called on Ed25519, P-256, P-384 | no, yes, yes | yes, yes, yes |
| the same with `--lto full` | no, no, no | yes, yes, yes |

Tests: the emitter's own test extended, passes; the two files around it, 109 tests, 83 pass and 26 fail, the
same 26 as on `dev` (they want clang 23).

**Do scrub or trap-wipe make the workaround unnecessary?**

- `trap-wipe`: no. It acts only when code traps.
- `scrub`: yes, for the deletion. With `@scrub` on the helpers in place of `@inline(never)`, the calls
  to `wipe_plain`, `wipe_slice` and `wipe_kept` are all in the release machine code. A helper that
  overwrites the stack below it is then not needed either, if the functions that hold the secret
  are marked themselves: see "vault3's deep copy" in `scrub.md`.

## Rerun

```sh
cd dropped-wipe/pkg     # on a copy: the compiler writes a cache beside the package
blood build wipecall --release --emit staticlib -o r.a
llvm-objdump -dr r.a    # look for the calls inside wc_plain, wc_slice and wc_kept
blood build wipecall --release --emit cdylib --emit-ir -o ir     # the IR before LLVM
opt -passes='default<O3>' -S ../volatile-memset.ll
```

## Draft upstream issue (NOT posted)

**Title:** `--release` deletes the call to a helper that only wipes its own stack with `volatile_zero`

**Body:** `std.mem.volatile_zero` is documented as a wipe the optimiser may not remove. It is
removed when the wiped memory is a local of a function with no other effect:

```blood
@inline(never)
fn wipe_stack() { let b: [u8; 4096] = [0; 4096]; std.mem.volatile_zero(mut b) }
```

Under `--release` no caller calls `wipe_stack`. The emitted IR is right (a volatile `llvm.memset`);
LLVM's `PostOrderFunctionAttrs` infers `memory(none)` for the function, because it ignores
`volatile` on a memset of an `alloca`, and `EarlyCSE` drops the call. A `store volatile` is not
affected. Following the memset with `call void asm sideeffect "", "r,~{memory}"(ptr %p)` keeps the
call. Seen with 0.0.22 on x86-64 Linux.
