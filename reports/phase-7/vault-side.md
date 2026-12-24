# Phase 7, the vault's side: what exists, what could move, what must not

Read at Vulti 336499a, `crates/vulti-core/src`: `vault.rs`, `emergency.rs`, `unlock.rs`, `seal.rs`,
`seal3.rs`, `vault3.rs`, `rng.rs` (2,401 lines). Pairing, sharing, FROST, co-signing, groups and the
post-quantum identities are another report's. "Not found locally" means that the crate's files in the
local cargo registry say nothing; no network was used.

**Recommendation in one line:** no primitive, no construction and no key of these modules moves to Blood
0.0.22. Of the 2,401 lines, 153 (labels, second-factor names, alternate sites, note lines) can move.

## 1. Lines per module

P: a primitive or construction, which stays in the implementation it has. L: logic around it. K: glue that
holds keys or decrypted entries, where a move changes where secrets live. T: tests. Whole lines, with
comments and blanks; code lines in brackets. A range belongs to one class, set by what it mostly does.

| Module | Lines | P | L | K | T |
|---|---|---|---|---|---|
| vault.rs | 932 | 99 (78) | 238 (166) | 595 (374) | 0 |
| emergency.rs | 759 | 336 (281) | 135 (71) | 253 (173) | 35 (30) |
| unlock.rs | 124 | 84 (77) | 40 (24) | 0 | 0 |
| seal.rs | 118 | 94 (81) | 24 (13) | 0 | 0 |
| seal3.rs | 230 | 145 (121) | 58 (39) | 27 (22) | 0 |
| vault3.rs | 207 | 125 (106) | 46 (28) | 36 (28) | 0 |
| rng.rs | 31 | 31 (22) | 0 | 0 | 0 |
| **Total** | **2,401** | **914 (766)** | **541 (341)** | **911 (597)** | **35 (30)** |

Most of L is imports, module text and the checks and types of public keys, which are of no use apart from
the code beside them. What can stand alone is `vault.rs` 184-336, 153 lines.

### Recommended boundary

| Module | Boundary | Rust that stays |
|---|---|---|
| rng.rs | All stays. Blood asks for random bytes through `vc_random`. | 31 |
| seal.rs | All stays; `vc_seal`, `vc_seal_ephemeral` and `vc_seal_open` in `seam/crypto.h` already are this module. | 118 |
| seal3.rs | All stays. Blood would call seal and open with a session's handle, never with a `HybridSecret`. | 230 |
| vault3.rs | All stays. `m` and what is derived from it never cross, not even as handles of their own: one handle, the session. | 207 |
| unlock.rs | All stays: two functions, scalar arithmetic on the device's share. | 124 |
| emergency.rs | All stays. Blood passes a passphrase and a code, and gets a handle of the opened key. | 759 |
| vault.rs | Labels, note lines and alternate sites (184-336) can move. The session, the record format and the author tag stay. The `Entry` type moves only if whoever reads entries (sync, merge) moves, and then decrypted entries live in Blood's memory. | 779 |

Rust left after phase 7: **2,248 lines** (2,401 - 153). The session has no functions in the reverse seam
yet (`vc_*` has hashes, HKDF, XChaCha20-Poly1305, P-256 and the P-256 seal); those would add Rust, and were
not written or estimated here.

Why the K lines stay: a Blood trap skips `defer` (Blood's PHASES.md says so), so a wipe written there may
not run; in Rust these are `Drop`, and run on every path but an abort.

## 2. What each module uses

### Crates (Cargo.lock at the pin) and audits

| Crate | Used for | Audit, from the crate's own files |
|---|---|---|
| p384, p256 0.14.0 (arithmetic, ecdsa, serde; p256 also group-digest); primeorder, primefield 0.14.0 | `x·R`, hybrid seal, retire key; `k`, device seal | "never been independently audited". Constant time is intended but "has not been thoroughly assessed to ensure that generated assembly is constant time". "USE AT YOUR OWN RISK". |
| elliptic-curve 0.14.3 | traits, scalars | not found locally |
| crypto-bigint 0.7.11 | field arithmetic under them | NCC Group, no significant findings; "the implementation has diverged significantly since the last audit" |
| ecdsa 0.17.0 | retire signature | "has never been independently audited for security!" |
| libcrux-ml-kem 0.0.12 (mlkem768) | the other half of the hybrid seal | portable and AVX2 code "formally verified using hax and F*". Not NEON, which `build.rs` turns on for every aarch64 build. Constant time is "best-effort". |
| libcrux-ml-dsa 0.0.12 (mldsa65, std) | the other half of the retire key | the same, NEON too |
| chacha20poly1305 0.10.1, chacha20 0.9.1, poly1305 0.8.0 | every AEAD here | one NCC Group audit, no significant findings. poly1305's AVX2 backend was not in it. |
| sha2 0.10.9 (compress), hmac 0.12.1, hkdf 0.12.4 | derivation, record tag, PBKDF2 | not found locally |
| curve25519-dalek 5.1.0 | the signing root's share in a code | the changelog names a Quarkslab audit; parts of 4.1.3 verified with Verus |
| subtle 2.6.1, ctutils 0.4.8, cmov 0.5.4 | comparison, selection | subtle: not found locally. ctutils, cmov: never audited, and each lists a past RUSTSEC advisory. |
| zeroize 1.9.2, getrandom 0.4.3 | wiping, randomness | not found locally |

So the curve that guards the vault, P-384, runs on code nobody has audited. That is so today, and is not
made better or worse by phase 7.

### Constructions

| Where | What |
|---|---|
| vault3 `wrap`/`unwrap` | HKDF-SHA256 of `x·R` (49) and `k` (32), info label, `R` and `P`; ChaCha20-Poly1305 of `m` |
| vault3 `from_m` | from `m`: two P-384 scalars (hash to scalar), ML-KEM and ML-DSA seeds, author and code keys (HKDF-SHA256) |
| seal3 | ephemeral P-384 ECDH and ML-KEM-768; HKDF-SHA256 over both secrets, info binding the ciphertexts and the recipient; ChaCha20-Poly1305 |
| seal | ephemeral P-256 ECDH, HKDF-SHA256, ChaCha20-Poly1305 |
| unlock | `x_i·R` with a Chaum-Pedersen proof; Lagrange combination in the exponent |
| vault | HMAC-SHA256 tag on a record; XChaCha20-Poly1305 for the device's own files; ECDSA P-384 with ML-DSA-65 for retirements |
| emergency | PBKDF2-HMAC-SHA256, its loop written here on `sha2::compress256`; ChaCha20-Poly1305; HKDF for the picture's key; Lagrange interpolation as points |

### Keys

| Key | Bytes | From | Kept | Wiped |
|---|---|---|---|---|
| `x` (P-384) | 48 | threshold key; never assembled | as shares, on each device | shares: sharing.rs |
| `k` (P-256 scalar) | 32 | Shamir; assembled at unlock | session | with `Keys`; after unlock |
| `m` | 32 | random | wrapped in `VaultPublic`; session | with `Keys`; its copies on the stack since `harden-cvault` |
| entry key | 48 + 64 | from `m` | session | with `HybridSecret` |
| ML-KEM private key | 2,400 | from the 64-byte seed at each use | not | not by libcrux; the stack is overwritten since `harden-cvault` |
| retire keys | 48 and 32 | from `m` | session | by `SigningKey` and `PqIdentity` |
| author key, code key | 32 each | from `m` | session | with `Keys` |
| local and co-sign keys | 32 | SHA-256(label, author key) | not | after use |
| seal keys (seal, seal3, wrap) | 32 | HKDF, one per seal | not | after use |
| emergency code's key | 32 | PBKDF2, 2^20 rounds, 16-byte salt | not | after use |
| picture key | 16 | random | in the picture | with `HiddenKey` |

### Nonces

| Where | Nonce | Why it is not used twice | Messages per key |
|---|---|---|---|
| seal, seal3, wrap | 12 zero bytes | a fresh ephemeral key, so a fresh AEAD key, for every seal | 1 |
| emergency code | 12 random bytes | fresh salt, so a fresh key, each time | 1 |
| picture key's sealed share | 12 random bytes | random only | one or two an export; 2^32 for a 2^-32 chance of a repeat |
| `seal_local` | 24 random bytes | random only | about 2^80 for the same chance |

All of it rests on the system's random generator. A generator that repeats would repeat keys.

### Labels

`vulti/entry/v1`, `vulti/seal/v1`, `vulti/seal/v3`, `vulti/vault-key/v3` (info and associated data),
`vulti/entry-key/v3`, `vulti/entry-kem/v3`, `vulti/retire-ec/v3`, `vulti/retire-pq/v3`,
`vulti/author-key/v3`, `vulti/code-piece-key/v3`, `vulti/decoy/v3`, `vulti/retire/v3` (ML-DSA context),
`vulti/unlock-dleq/v1`, `vulti/emergency/v1` (associated data), `vulti/emergency/key/v2`,
`vulti/local/v1/` with the caller's label, `vulti/cosign-request/v1`. No two uses share one.

### Formats

| What | Written | Read |
|---|---|---|
| wrapped `m` | `03 ‖ R (49) ‖ ciphertext (48)` | the same only |
| hybrid seal | `03 ‖ R (49) ‖ ML-KEM (1,088) ‖ ciphertext ‖ tag`, 1,154 over the plaintext | the same only |
| device seal | `R (33) ‖ ciphertext ‖ tag`, no version byte | the same only |
| emergency code | 5; 6 with the picture's sealed share | 3 to 6. 3 and 4 have no share of the signing root. |
| picture's sealed share | 4 | 3 and 4 |
| PBKDF2 rounds in a code | 2^20 | 2^10 to 2^24; authenticated, so a stored code cannot be turned down |

An old version can only be read as itself: the size must fit the version, and the version is authenticated.

### Constant time

| Where it matters | Met by |
|---|---|
| record tag, co-sign proof | `verify_slice` of hmac: subtle's comparison, the crate's promise |
| AEAD tags | the AEAD crate, the same |
| P-384 and P-256 with a secret scalar | the crates' intention, by their own words not assessed |
| ML-KEM decapsulation | "best-effort", and NEON is outside what was verified |
| `HiddenKey` equality | by hope: a fold written by hand, with nothing to stop the compiler |
| `seal::open_with_x` | not: the second try runs only for one of the two signs of the point. It tells the sign, one bit of no use, of a point used once. |
| `Scalar::from_repr` on opened bodies | the crates' `CtOption`; the bytes are authenticated by then |

### Randomness

One source: `rng.rs`, `getrandom::fill`, which panics if the system gives none. It has no seed, no test
mode and no feature that makes it predictable. Every function takes `impl CryptoRng`, and the FFI passes
`OsRng`; seeded generators are in tests only. getrandom can be given another backend by a compiler flag
(`getrandom_backend`); nothing in the repository sets one.

## 3. What Blood 0.0.22 offers

**This is a measurement of Blood's library, for the owner. It is not a proposal to use it.** Blood says of itself:

- README.md: "The ownership checker has known gaps … The cryptography and TLS are unaudited. **Do not use
  them in production.**"
- SKILL.md: "Pre-alpha: No back-compat before 1.0. Crypto (`std.crypto`, …) and TLS … are unaudited —
  **not for production**."

| | |
|---|---|
| Has | SHA-1, SHA-2, SHA-3, SHAKE, BLAKE2, MD5; HMAC, HKDF, PBKDF2, scrypt, Argon2; ChaCha20-Poly1305, AES-128/256-GCM; X25519, Ed25519; SipHash |
| Lacks, and these modules need | P-384 and P-256, scalar arithmetic on any curve, ML-KEM, ML-DSA, XChaCha20-Poly1305 |
| Constant time | claimed in doc comments for `ct_eq` and its kind, the HMAC check and the Poly1305 tag. Its PHASES.md: no dynamic constant-time test on arm64. |
| Secrets | `linear struct Secret<T>`, on the heap, wiped by an explicit call; a trap skips `defer` |
| Hardware | AES-GCM reports its hardware path here. SHA-256 at 3.2 GB/s can only be hardware (inferred from the speed). |

The lacking row settles it for this side of phase 7: of the seven modules only PBKDF2, HKDF, HMAC and
ChaCha20-Poly1305 have a counterpart at all.

### Known answers and random comparisons

Vectors from the crates' own test files in `~/.cargo/registry/src/index.crates.io-1949cf8c6b5b557f/`.

| Primitive | Vectors | Blood | Random inputs against the Rust crate, 100,000 each |
|---|---|---|---|
| SHA-256 | sha2-0.10.9/tests/data/sha256.blb | 3 of 3 | 0 differ |
| SHA-512 | sha2-0.10.9/tests/data/sha512.blb | 3 of 3 | 0 differ |
| HMAC-SHA256 | hmac-0.12.1/tests/data: RFC 4231, Wycheproof | 7 of 7, 66 of 66 | 0 differ; check: 0 differ, half of the tags wrong |
| HKDF-SHA256 | hkdf-0.12.4/tests: RFC 5869, Wycheproof | 3 of 3, 102 of 102 | 0 differ |
| ChaCha20-Poly1305 | chacha20poly1305-0.10.1/tests: RFC 8439 2.8.2, Wycheproof | 1 of 1; 233 opened and 60 refused, of 293 | seal: 0 differ; open: 0 differ, half altered |
| AES-256-GCM | aes-gcm-0.11.1/tests/aes256gcm.rs, NIST CAVS | 375 of 375, both ways | not compared: no AES-GCM crate in Vulti's lock |
| X25519 | aws-lc-rs-1.20.0/src/agreement/agreement_tests.rs, RFC 7748 | 1 of 1 | 0 differ (curve25519-dalek 5.1.0) |
| Ed25519 | RFC 8032 test 1, in aws-lc-rs-1.20.0/src/ed25519.rs and ed25519-3.0.0/tests/hex.rs | key and signature | key, signature and check: 0 differ (ed25519-dalek 3.0.0) |

The random messages were up to 4 KiB (200 bytes for Ed25519), from one seed. X25519 and Ed25519 have one
published vector each here: the evidence for them is the comparison. Odd Ed25519 inputs, where libraries
differ on purpose (points of small order, encodings that are not canonical), were not tried.

### Speed

Nanoseconds a call, fastest of 31 batches, through the C seam for Blood. This arm64 Mac, one thread; the load
average was 10, from other work, so read these as rough.

| | Rust | Blood |
|---|---|---|
| SHA-256, 64 B / 4 KiB | 216 / 7,319 | 35 / 1,262 |
| SHA-512, 64 B / 4 KiB | 143 / 4,745 | 84 / 2,160 |
| HMAC-SHA256, 64 B / 4 KiB | 543 / 7,836 | 115 / 1,327 |
| HKDF-SHA256, 32 bytes | 907 | 166 |
| ChaCha20-Poly1305 seal, 64 B / 4 KiB | 191 / 6,183 | 203 / 1,839 |
| ChaCha20-Poly1305 open, 64 B / 4 KiB | 197 / 5,635 | 204 / 1,725 |
| X25519 | 15,743 | 16,672 |
| Ed25519 sign, from the seed | 13,821 | 8,271 |
| Ed25519 check | 15,166 | 16,052 |

The hash gap is not Blood's merit: sha2 0.10.9 uses the CPU's SHA-256 instructions on arm64 only with its
`asm` feature, which Vulti does not turn on. The branch `harden-hashes` closes it in Rust.

### Timing leaks

Two classes of input in random order, one timing each, Welch's t between them. The usual bound is 4.5:
above it the two can be told apart. Three runs of 2,000,000 samples a row, each with its own seed; the
largest value outside the control is 3.1.

| Operation, and the two classes | Median, ns | t, all | t, fastest 99% | t, fastest 90% |
|---|---|---|---|---|
| control: a comparison that stops early; tag wrong in its first or last byte | 41 / 41 / 0 | -12.9 / -8.8 / -89.2 | -727.7 / -642.9 / -502.2 | -727.7 / -642.9 / -502.2 |
| Rust HMAC check; tag wrong in its first or last byte | 917 / 916 / 833 | 1.4 / 0.2 / 1.1 | -2.0 / -2.4 / 0.5 | -1.7 / -3.1 / 0.6 |
| Blood HMAC check; the same | 125 / 125 / 166 | -0.2 / 0.6 / -0.5 | 1.2 / -0.2 / -1.0 | 1.7 / -0.3 / -0.5 |
| Rust ChaCha20-Poly1305 open; tag wrong in its first or last byte | 291 / 250 / 250 | 0.7 / -0.7 / -0.9 | -2.8 / -1.4 / -0.3 | -2.5 / -0.3 / 0.3 |
| the same; tag or ciphertext wrong | 250 / 209 / 250 | 0.6 / 0.7 / 0.6 | 0.1 / -2.6 / -1.3 | 1.1 / -2.6 / -0.7 |
| Blood ChaCha20-Poly1305 open; tag wrong in its first or last byte | 333 / 292 / 375 | 1.9 / 0.2 / 1.2 | 1.1 / 2.1 / 0.3 | 0.3 / 1.8 / -0.1 |
| the same; tag or ciphertext wrong | 333 / 292 / 333 | 0.2 / 0.2 / 0.3 | 0.1 / -0.4 / 0.6 | -1.6 / -0.5 / 0.8 |

What this can and cannot say. It looks for one kind of leak, in two operations, for one key, on one CPU
whose timer steps by about 42 ns; a difference of a few cycles would need far more samples. The third column is of
everything, interruptions included; the last two leave out the slowest 1% and 10%. The control,
a comparison that stops at the first difference, is found at once, so the method works here. **No leak
found is not constant time shown**, for Blood or for Rust.

How to run it again: the harness was scratch and is not kept in the repository. It exported Blood's
functions as a C library and called them and the crates from one Rust program.

## 4. Needs the owner and a cryptographer

In `reports/hardening/cvault.md`, with the hardening.
