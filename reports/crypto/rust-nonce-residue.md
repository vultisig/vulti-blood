# What ECDSA signing in the Rust crates leaves on the stack

2026-12-25. Linux x86-64 only, rustc 1.100.1, crates as locked by Vulti at `3f6bfc16`: p384 0.14.0, p256 0.14.0, ecdsa 0.17.0, rfc6979 0.6.0,
elliptic-curve 0.14.3, primeorder 0.14.0, primefield 0.14.0, crypto-bigint 0.7.11, zeroize 1.9.2. k256 is not in the lock file: not measured.
Test keys only, made in each run. Nothing here computes a key from what is left. Program: `harness-nonce-residue/`.
Draft for upstream: `rust-nonce-residue-upstream-draft.md`.

## Answer

1. **It is more than sync.md found.** After a bare `SigningKey::sign`, the **whole** nonce is in dead stack, for P-384 and P-256, with and without LTO,
   for 20 of 20 fresh keys in each. (280 and 192 bits was what a longer operation had left over of it.)
2. **Upstream knows, in public, and has a policy.** `RustCrypto/signatures` issue #1472 (open, 2026-10-23) names the same variables, without a
   measurement. `RustCrypto/meta` #38: temporaries on the stack are for the caller to clear, with `zeroize::zeroize_stack`. So this is not an
   unknown vulnerability to disclose; the draft is written as measurements for that discussion.
3. **The caller's wipe works.** The signature in a function never inlined, then `zeroize_stack::<16 KiB>()`: nothing left, both curves, both builds.
   Signing used at most 6,023 bytes of stack. Wiping variables inside the crates does not do it (below).
4. **vulti-core:** a passkey sign-in (`Passkey::assert`, P-256) leaves the whole nonce after the passkey is dropped, 20 of 20. The P-384 retirement left
   **nothing** in the two builds made here, though harness-sync's build did leave part: it depends on the build.

## For the owner

- vulti-core already has the remedy, `seal3::off_the_stack` (96 KiB), around unlock, seal and open. By reading, three places sign without it:
  `Passkey::assert`, `UnlockedVault::sign_retirement`, `SoftwareIdentity::sign` (pairing.rs). Recommended: put it round those three. It
  changes no signature and no format. Nothing was changed here.
- Upstream: since the subject is public already, a comment on #1472 or meta #38 fits better than a private advisory. Their SECURITY.md asks for private
  reports of vulnerabilities, so the private form is the cautious choice. Yours to decide; nothing was posted.
- sync.md says "Missing: the top 104 bits". True of what it measured, not of the crate.

## Method

256 KiB of stack is filled with a pattern, one call is made over it, and the stretch is copied and searched. Looked for: the nonce, its inverse, the key,
`r*key`, `z+r*key`, each as big-endian bytes, as limbs and as Montgomery limbs; the nonce's signed radix-16 digits; the RFC 6979 generator's K and V (as bytes,
as hash words, K xor each HMAC pad). 22 forms for P-384, 23 for P-256. The values are worked out beforehand from the program's own key by RFC 6979, and checked:
the nonce's point has `x = r`. Runs under 8 bytes (16 digits) are not seen. Output is names, places and lengths.

## 1. A signature

Longest run in bytes / number of places. "Whole" is 48 for P-384, 32 for P-256. "lto" is opt-level 3 with `lto = true`; "release" is plain `--release`.

| left by `SigningKey::sign` | P-384 lto | P-384 release | P-256 lto | P-256 release |
|---|---|---|---|---|
| nonce, bytes | whole / 2 | whole / 1 | whole / 2 | whole / 2 |
| nonce, the form it is computed with (Montgomery; P-256: limbs) | whole / 5 | whole / 2 | whole / 7 | whole / 2 |
| 1/nonce | whole / 1 | whole / 1 | none | whole / 1 |
| `z+r*key` | 9 / 5 | none | whole / 2 | none |
| key | none | none | 16 / 1 | none |
| generator K (xor opad) | whole / 1 | none | whole / 1 | none |
| generator V | whole / 2 | none | whole / 3 | none |
| stack used, bytes | 6,023 | 5,295 | 3,119 | 3,271 |

Places lie 0.7 to 2.9 KiB below the call. Exact ones: `results/lto-sign.txt`, `release-sign.txt`. Counts of places shift by one or two between runs where a neighbouring
byte happens to match, and between builds.

## 2. Which step

Each step run alone (`results/lto.txt`, `release.txt`), then `zeroize` added at one place at a time to scratch copies of the crates (`tools/zeroize.patch`,
`tools/variants.sh`, `results/variant-*`). What went, in the whole signature:

| place, by source | alone it leaves | wiping the variable |
|---|---|---|
| `k_bytes`, `ecdsa/src/hazmat.rs`, `sign_prehashed_rfc6979` | the nonce as bytes | removes the whole P-384 byte copies; P-256 keeps one with lto |
| `k`, same function, returned by value through `CtOption` and `Option` | the nonce as limbs, whole | lto: whole copies gone, 8 to 16 byte spills stay. release: **one whole copy stays** |
| `k_inv`, `sign_prehashed`; `Invert` returns by value | 1/nonce whole, pieces of the nonce | P-256: gone. P-384: **whole copy stays**, both builds |
| `z + r*d`, an unnamed temporary there | that sum | mostly gone |
| `HmacDrbg` K and V, `rfc6979/src/hmac_drbg.rs`; no `Drop` | not run alone | **no visible change**: the copies are other temporaries |
| `Radix16Decomposition`, base-point multiplication | all the nonce's digits | not found after a whole signature; later steps write over it |

- `hazmat::sign_prehashed` with the nonce given by reference leaves no copy of the nonce, only the inverse or the sum. So the nonce's copies come
  from making it (`sign_prehashed_rfc6979`), not from inverting or multiplying.
- **All five wipes together:** no whole nonce with lto (8 to 9 byte pieces), but with plain release one whole copy stays for both curves, and P-384 keeps
  1/nonce whole in both. A local `zeroize` is therefore not enough.
- Vulti turns on `zeroize` in sha2 and hmac: the nonce is left whole all the same (`variant-features-*`).
- Limit: a patch also moves the frames, so "this variable is that copy" is inferred from what disappears. No debugger watch was used.

## 3. Persistence, standalone

| after the signature | P-384 lto | P-384 release | P-256 lto | P-256 release |
|---|---|---|---|---|
| nothing | whole | whole | whole | whole |
| SHA-2 of 1 MiB | whole | 1/nonce whole | whole | whole |
| `format!` | whole | whole | 8 bytes | whole |
| a file read | whole | whole | 16 bytes | 1/nonce whole |
| a sort of 10,000 numbers | whole | whole | whole | whole |
| a thread made and joined | whole | whole | 8 bytes | whole |
| a verification, another key | none | none | none | none |
| a signature, another key | 8 bytes | none | 8 bytes | 12 bytes |

(The nonce's longest run. Where only its inverse is whole, that is said.) A second signature leaves its own nonce there. Only one call after the signature was tried, at the same depth.

## 4. vulti-core

`harness-nonce-residue/core`, public API, a new test vault or passkey each time, 20 each, built with `lto = true` as Vulti is and once without. The signature found in
the result is checked to be the one searched for. The same binary finds a bare signature's nonce, so the search works there.

| operation | nonce left |
|---|---|
| `reconcile` retiring a record, two logs; `resolve` accepting a save; session open, then dropped (the lock) | none, both builds |
| the same, then the log written as JSON; or a login saved while locked | none, both builds |
| `Passkey::assert`, then the passkey dropped | **whole, both builds** |
| the same, then `zeroize_stack::<16 KiB>` | none |

- **Differs from sync.md**, whose Rust rows had 35 and 24 bytes after `reconcile` and `resolve`. Its results were read, not run again (it needs the Blood
  library). Likely cause, not proved: after the ECDSA half, the ML-DSA half and later opens use up to 150 KB of the same stack and write
  over most of it; which gaps they skip depends on how the binary is laid out. "None" here is no promise for the app's binary.
- In an earlier build of this program the 16 KiB wipe after a direct call of `assert` did **not** clear it (nonce still whole; presumably inlined, that
  output was not kept); in the final build it did. The signature must sit in a function marked `#[inline(never)]`, as zeroize's documentation says. `off_the_stack` does that.
- Not run: the unlock by two devices (the vault's own first session was used), pairing's signature (found by reading), the FFI library, the apps, any
  Mac, phone or arm64.

## 5. Controls

A copy left on purpose is found (whole, 20 of 20, each curve and build). After a signature and 128 KiB overwritten: nothing.

## 6. Upstream, read only

- `signatures` #1472, open: k, 1/k and the generator's state are not zeroized; names ecdsa 0.17.0 and rfc6979 0.6.0. The answer there: the state will be
  cleared (PR #1474, open), the stack copies are "deliberately not zeroized". Its reporter accepts that.
- `meta` #38, open since 2026-09-12: maintainers prefer "do not erase temporaries explicitly ... and recommend to use `zeroize::zeroize_stack` in
  user code". Commenters measured AES, SHA-3, ML-KEM and ML-DSA there; no ECDSA.
- Advisories of both repositories (3 each): none about this. No matching title in the search pages read; only the first page of "zeroize" (25 of 38, 25 of 73) and
  of "stack" in `signatures` (25 of 59) was read. The rustsec.org package pages were refused by this network.
- SECURITY.md, the same in both: report vulnerabilities privately through GitHub's security advisory form, not as a public issue; 90 days; fixes go to the most
  recent release only.
- **The locked ecdsa 0.17.0 is not the newest and is yanked**, according to RUSTSEC-2026-0675: 0.17.1 (2026-12-09) fixes P-521 prehash signing. The advisory says P-256 and
  P-384 are not affected, and it carries a withdrawal date of 2026-12-15. By reading, `hazmat.rs` on the main branch still has the same `k_inv` line.
  0.17.1 was **not measured**: it is not in the lock file.

## 7. The fix in vulti-core, as a patch for review (decision 17)

`rust-nonce-residue/vulti-stack.patch`: three commits on `3f6bfc16`, `git am`. Applied to no branch, pushed nowhere. Each puts the existing `seal3::off_the_stack`
(96 KiB) round the ECDSA call and changes nothing else. The helper fits all three.

**Correction:** `SoftwareIdentity` is "for tests and development only" by its own comment. "For the owner" above gave it the same weight as the others; the passkey is the one that matters.

Longest run / places, 20 keys each, `harness-nonce-residue/fix`, places in `results/fix-*`. The scanner calls `sign_retirement` through a function added to scratch copies only (`tools/probe.rs`).

| path | build | nonce before | key before | after, all forms |
|---|---|---|---|---|
| `Passkey::assert` | LTO | 32 (whole) / 5 | 24 / 4 | nothing |
| | no LTO | 32 (whole) / 3 | 32 (whole) / 2 | nothing |
| | opt-level s | none | none | nothing |
| | opt-level 2, one codegen unit | none | 32 (whole) / 1 | nothing |
| `SoftwareIdentity::sign` | LTO | 32 (whole) / 6 | 8 / 2 | nothing |
| | no LTO | 32 (whole) / 3 | none | nothing |
| | s; 2 | none | none | nothing |
| `UnlockedVault::sign_retirement` | all four | **none** | none | nothing |

- **The retirement has no residue to show here.** Its ML-DSA half runs next and uses about 137 KB of the same stack. The one sighting is harness-sync's (sync.md), in another build.
  That commit rests on it, and has no test that fails without it; its message says so. The wipe covers the ECDSA half only: what ML-DSA leaves was not looked for.
- **Outputs unchanged:** 200 fixed seeds a path, the same digest of all outputs before and after in the four builds; every signature verified (ML-DSA's too), and equal to the one
  the crate makes with the same key.
- **New tests**, `tests/nonce_wipe.rs`, x86-64 only: the passkey's and the identity's fail without the fix and pass with it, in dev and in release. fmt clean; clippy `-D warnings` clean.
- An early version of the scanner showed 16 bytes of the key after the fix: its own copy, in saved registers. The key is now read after the run.

`cargo test --locked -p vulti-core --no-fail-fast`, passed / failed / ignored:

| | before | after |
|---|---|---|
| dev | 631 / 2 / 15 | 634 / 2 / 15 |
| `--release` | 640 / 0 / 8 | 643 / 0 / 8 |

The three more are `nonce_wipe.rs`. The two dev failures are the same with and without the patch, both in `protocol_wipes`:
`the_allocator_sees_a_secret_that_is_freed_and_one_that_is_wiped` and `a_handshake_held_on_the_heap_is_wiped_when_dropped`. The suites partly ran beside each other and other builds.

**Cost:** 0.3 to 3 microseconds a signature. Microseconds a call, LTO build, the least of 15 means of 200 calls, three turns each, nothing of mine beside it (`results/fix-time.txt`):

| | before | after |
|---|---|---|
| `Passkey::assert` | 83.1 to 83.6 | 83.6 to 84.9 |
| `sign_retirement` (one fixed ML-DSA seed) | 310.4 to 310.8 | 310.7 to 312.8 |
| `SoftwareIdentity::sign` | 43.0 to 44.6 | 46.0 to 46.3 |

**Not covered:**
- Registers, the heap, and anything the kernel saved. arm64 and macOS: not run; the new tests do not run there.
- `Passkey::create`, `public_key_cose` and `register` handle the passkey's key without the helper: by reading, not measured.
- Signing outside the core, by reading. Swift: `Identity.swift` (Secure Enclave, or CryptoKit in software), `SshAgent.swift` (the same two). Android: `Keys.kt` (Keystore). Desktop:
  `SoftKeys.kt` (Java's `SHA256withECDSA`, in software), and the TPM and Windows keys. Passkeys are signed by the core in all apps (`passkeyAssert`).
- More stack: these calls now need about 99 KB where they used 4 to 5 KB. No thread that small was looked for in the apps.

## Run it again

```
cd harness-nonce-residue
cargo build --locked --release && cargo build --locked --profile lto
target/lto/nonce-residue [sign|keep]
python3 tools/summary.py results/*.txt
(cd core && cargo run --locked --release)
# wipes: copy ecdsa-0.17.0, rfc6979-0.6.0, primeorder-0.14.0 from cargo's registry to P, patch -d P -p0 < tools/zeroize.patch, then
tools/variants.sh P lto OUT
```

## Not checked

arm64, macOS, Windows, 32-bit; other rustc or crate versions; opt-level s/z; the `fiat` back end; registers, heap, swap or core files; randomized
signing; forms other than those listed.
