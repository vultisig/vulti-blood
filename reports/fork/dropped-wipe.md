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

**Fix in the compiler (checked in IR only, not made).** Follow the `memset` with an empty
side-effecting `asm` that takes the pointer. With it, `opt -O3` keeps the call. It belongs where
Blood emits `VolatileZero` (`compiler/llvm/llvm_rt_views.blood`), and std needs no change.

**Do scrub or trap-wipe make the workaround unnecessary?**

- `trap-wipe`: no. It acts only when code traps.
- `scrub`: not settled yet. By design its wipe is made of volatile stores, which LLVM keeps, but
  the first try failed: a `@scrub` function that returns a number does not compile (a fault in the
  branch, being fixed). It also clears only its own frame, while the port's helper clears 96 KiB
  below the caller, so each function under it would need the mark too.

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
