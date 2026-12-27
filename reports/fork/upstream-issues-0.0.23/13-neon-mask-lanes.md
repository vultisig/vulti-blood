Title: [compiler] arm64: `bitmask()` of two combined 32-lane compares is built a lane at a time
Labels: bug, compiler

**Version**
`blood 0.0.23` (tag v0.0.23, f3fc22cb, your release binary) and dev at 20de4302. The file named below is the same on f80a1fe2.

**Platform**
Built on Linux x86_64 (Ubuntu 24.04) with `--target aarch64-linux-gnu`. The built-in libLLVM and `BLOOD_RELEASE_CC=clang` (clang 18) give the same.

**Minimal reproduction**
```blood
namespace pairs

/// Lanes where `a` holds `x` and `b` holds `y`.
@inline(always)
fn both(a: [u8], b: [u8], at: u64, x: u8, y: u8) -> simd<bool, 32> {
    (std.simd.u8x32.load(a, at) == x) & (std.simd.u8x32.load(b, at) == y)
}

/// A bit for each lane of the first 64, or 0.
@export("pairs_mask")
pub fn mask(a: [u8], b: [u8], x: u8, y: u8) -> u64 {
    if a.len() < 64 || b.len() < 64 { return 0 }
    let lo = both(a, b, 0, x, y)
    let hi = both(a, b, 32, x, y)
    if (lo | hi).bitmask() == 0 { return 0 }
    lo.bitmask().to_u64() | (hi.bitmask().to_u64() << 32)
}
```
`package.blood`: `Package { name: "pairs", version: "0.1.0", ffi: Ffi { symbols: ["pairs_*"] } }`
```sh
blood build pairs --release --emit staticlib --target aarch64-linux-gnu -o x.a
llvm-objdump -d x.a
```

**Expected**
As for one compare: `and` with the weights, `addp`, `fmov`.

**Actual**
`pairs_mask` has 259 instructions, 64 of them `umov` and 60 `mov v.b[i], w`: both masks go through general registers a byte at a time. With clang 257, 64 and 60. The answers are right.

`emit_lane_movemask` in `compiler/llvm/simd/movemask.blood` writes, for 32 and 64 lanes, `trunc <32 x i8>` to `<32 x i1>`, `sext` back, and then the `shufflevector` into 16-lane chunks. When the
input is itself an `and` of compares that has another use, LLVM keeps it as a `<32 x i1>`, for which NEON has no register. With the `shufflevector` first and `trunc` and `sext` on each
`<16 x i8>` chunk, as the wasm32 path does, the same function has 134 instructions and no `umov`.

The block scan of `std.bytes.find` for needles of 4 to 8 bytes (`scan_pair128`) has this shape, so each hit there pays for it.

**Kind**
Slow code, not wrong code.
