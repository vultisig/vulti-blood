Title: [compiler] Would a static library for `arm64_32-apple-watchos` be welcome?
Labels: enhancement

**Problem**
`--target arm64_32-apple-watchos` is refused: "arm64_32 (ILP32 watchOS) is not supported: Apple app slices are arm64 LP64 only". I take it that this is on purpose, so this is a question first.

Apple Watch Series 4 to 8, SE and SE 2 and the first Ultra run `arm64_32` only; `arm64` came with Series 9 and Ultra 2. An app that supports watchOS 10 needs both slices, so its core cannot be written in Blood for now, or has to be written twice. Read on 0.0.25 (427981f4) and dev (fa9bf527).

**Proposed behavior**
`blood build PKG --release --emit staticlib --target watchos-arm64_32 -o libfoo.a`, for libraries alone, as for the other Apple app targets. The instruction set is arm64's; pointers, `size_t` and `long` have 32 bits. `PtrWidth.B32` is there for WebAssembly already, so what I see as new is:
- a profile that differs from `watchos-arm64` in its pointer width and its CPU floor (no dot product, no SHA-3);
- the C aggregate rules for 32-bit pointers, which clang can be compared with;
- the runtime's calls to Apple's C library with a 32-bit `size_t`.

**Alternatives**
- Keep the refusal, and say in `docs/targets.md` that older watches are out of scope: that would settle it as well.
- Ship the older slice from another language.

One difficulty to name: Apple's simulator runs `arm64`, so only a real watch can run the result.

If you would take it, I can try it on a fork and report what it needs. If not, a short no is fine.
