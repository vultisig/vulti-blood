Title: [compiler] `--release` drops the call to a helper whose only effect is `volatile_zero` on its own local
Labels: bug, compiler

**Version**
`blood 0.0.23` (tag v0.0.23, f3fc22cb) and dev at 20de4302, both built from source on Linux. Also 0.0.22.

**Platform**
Linux x86_64 (Ubuntu 24.04), clang 18.1.3. Built-in libLLVM and `BLOOD_RELEASE_CC=clang` behave alike.

**Minimal reproduction**
```blood
namespace repro

@inline(never)
fn clear() {
    let buf: [u8; 4096] = [0; 4096]
    std.mem.volatile_zero(mut buf)
}

@export("entry")
pub fn entry(x: u64) -> u64 { clear(); x + 1 }
```

**Command**
```sh
blood build . --release --symbols --emit staticlib -o lib.a   # package.blood: ffi: Ffi { symbols: ["entry"] }
objdump -dr lib.a | grep 'repro\.clear'
```

**Expected vs actual**
- Expected: `entry` calls `clear`. `std.mem.volatile_zero` is documented as a volatile write "that the optimizer may not drop as a dead store".
- Actual: no call to `clear` is left in the release build. A `--dev` build keeps it.

The IR Blood emits is right: the call and a volatile `llvm.memset` are there. LLVM's function-attribute pass then infers `memory(none)` for `clear`, as it
does not count `volatile` on a `memset` of the function's own stack, and the call goes as dead code. An empty `asm sideeffect` that takes the pointer, emitted
after the memset, keeps the call; a patch that does this is commit 321825fc on https://github.com/vultisig/blood/tree/vulti/all-0.0.23.

**Kind**
- None of the listed ones exactly: a documented guarantee of `std` that release code does not keep. A hardening gap
