# Draft issues for anomalyco/blood

Not posted. Each is written as a feature request against Blood 0.0.22 on
macOS arm64, from porting XChaCha20-Poly1305, ML-KEM-768, ML-DSA-65 and
FROST(Ed25519) to Blood and comparing them byte for byte with Rust
libraries. None names the product. No existing upstream issue matched any
of these in a search on 2026-12-25.

---

## 1. Constant-time code: a way to mark data secret and have the compiler check it

**Problem.** Blood has no way to say a value is secret, so nothing stops
variable-time operations on it and nothing checks what the optimizer emits.
Three things we saw while writing constant-time code:

- Default overflow-checked arithmetic put six trap branches (`b.vs`) on a
  secret-derived sum inside ML-DSA signing. `@overflow(wrap)` removes them,
  but forgetting it is silent.
- Branch-free mask selects in source were rewritten to `cmp; csel` / `cset`,
  including inside `std.crypto.ct_is_zero_u64` despite `black_box`. Harmless
  on arm64, but it shows source-level intent is not preserved.
- `std.crypto.ct_eq` returns `bool`, which invites a branch on the result.

**Request.** A secret marker (attribute or `Secret<T>`-based) with a check
that rejects a secret as a branch or loop condition, index, `/` or `%`
operand, operand of checked arithmetic, or argument to an unchecked function,
plus an explicit declassify. Mask-returning variants of the `ct_*` compares.

---

## 2. A constant-time checker in `blood test`

**Problem.** Verifying constant-time behaviour today means disassembling the
release library and reading every conditional branch by hand, per target and
per compiler version.

**Request.** A test mode in the spirit of ctgrind / dudect: mark inputs
secret in a test and fail if a branch or memory address depends on them, or a
built-in statistical timing harness.

---

## 3. Wipes do not run when code traps

**Problem.** A trap skips `defer`, so wipes of keys and intermediate state do
not run (`std/crypto/secret.blood` notes this). For a C-ABI library export a
trap returns to the caller with the secrets still in memory.

**Request.** Either run `defer` on trap up to the export boundary, or a
registry of secret regions that the trap path zeroes.

---

## 4. Secrets that cannot be wiped: registers, spills, moved-from values, `Copy` structs

**Problem.**

- HChaCha20 keeps its 16 state words in registers; the wipe in source becomes
  stores to a stack slot that never held state, and the registers keep the
  state at return.
- Moving a linear value leaves its bytes in the source slot. A function that
  returns linear FROST nonces leaves both on the dead stack frame.
- `volatile_zero` does not accept a `Copy` struct of named fields.
- `volatile_zero` is emitted as `bzero` and plain stores. They survived in
  our builds, but they are not volatile.

**Request.** Wipe-on-move for linear or marked types; a function attribute
that zeroes the stack frame and call-used registers on return (LLVM's
`zero-call-used-regs` covers the registers); truly volatile wipe stores;
`volatile_zero` for plain structs.

---

## 5. `blood build --emit ir` refuses a library package

**Problem.** In a package with exports and no `entry:`, `--emit ir` is
refused, so the IR of a static or dynamic library cannot be inspected.

**Request.** Allow `--emit ir` (optimized, honouring `--release` / `--opt`)
for library packages, and ideally `--emit asm`.

---

## 6. watchOS arm64_32

**Problem.** `--target arm64_32-apple-watchos` is refused ("Apple app slices
are arm64 LP64 only"). Apple Watch Series 4 to 8, SE and the first Ultra run
arm64_32 only, which is most watches on watchOS 10 and 11.

**Request.** Is arm64_32 planned or ruled out? If ruled out, would a
maintained out-of-tree target be workable?

---

## 7. Static libraries beyond Apple arm64 and Linux

**Problem.** `--emit staticlib` is refused for macos-x64, windows-x64,
windows-arm64, android-arm64 and wasm32. Embedding Blood in an existing app
on those platforms needs it.

**Request.** Static library output for those targets, or a note on which are
planned.

---

## 8. Smaller gaps met while porting cryptography

- No 128-bit integer: every wide product is hand-written carries.
- Array lengths must be literals, so parameter sets cannot size storage from
  a constant.
- `priv` fields are readable from other namespaces in the same package.
- `try f() catch {…}` is rejected with "no failure reaches this catch";
  `try { f()? } catch {…}` works.
- A trapped C export returns 0, which can also be a valid result; callers
  must read `blood_last_trap_code()` after every call.
- `std.crypto` has no XChaCha20-Poly1305 or HChaCha20 (already requested in
  #1575), no P-256/P-384, and exposes no Ed25519 field, scalar or point
  arithmetic.
