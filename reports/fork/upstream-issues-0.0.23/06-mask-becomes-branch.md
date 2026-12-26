Title: [compiler] a branch-free mask in a loop is compiled to a branch in `--release`
Labels: bug, compiler

**Version**
`blood 0.0.23` (tag v0.0.23, f3fc22cb) and dev at f80a1fe2, both built from source on Linux.

**Platform**
Linux x86_64 (Ubuntu 24.04), clang 18.1.3. Built-in libLLVM and `BLOOD_RELEASE_CC=clang` behave alike.

**Minimal reproduction**
```blood
namespace repro

const ADD: [u64; 5] = [0x1111111111111111, 0x22222222, 0, 0x100000000, 0x33333333]

/// Arithmetic shift right.
@overflow(wrap)
fn sar(x: u64, n: u64) -> u64 { (x >> n) | ((0 - (x >> 63)) << (64 - n)) }

/// Adds ADD to `words` when the top bit of `flag` is set, else 0. Written with a mask, no branch.
@overflow(wrap)
@export("add_masked")
pub fn add_masked(flag: u64, mut words: [u64]) requires words.len == 5 {
    let mask = 0 - (flag >> 63)
    let carry: u64 = 0
    for i in 0..5 {
        let sum = words[i] + (ADD[i] & mask) + carry
        words[i] = sum & 0x3fffffffffffffff
        carry = sar(sum, 62)
    }
}
```

**Command**
```sh
blood build . --release --symbols --emit staticlib -o lib.a   # package.blood: ffi: Ffi { symbols: ["add_masked"] }
objdump -d lib.a
```

**Expected vs actual**
- Expected: one conditional jump, the length check. The source chooses with a mask so that the code has no branch on `flag`.
- Actual: a second one, on `flag`:
```
test   %rdi,%rdi
js     ...
```

This is LLVM's loop unswitching: `x & mask`, the same mask in every turn, becomes two copies of the loop. `black_box` on the mask prevents it, as `std.crypto.ct_*` does. A
hardening gap, not wrong results: code meant to be branch-free is not, and the compiler does not say so. Useful would be a way to state it that the compiler keeps, or a line in the docs of
`std.crypto.ct` that a hand-written mask needs `black_box`. A patch that turns the pass off for release code is commit c553cc4c on
https://github.com/vultisig/blood/tree/vulti/all-0.0.23.

**Kind**
- None of the listed ones: generated code differs from the source's intent
