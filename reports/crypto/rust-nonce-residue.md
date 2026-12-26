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

> **Scope of the "clean after" results in section 7:** x86-64 Linux when written. Section 8 has 64-bit ARM Linux, emulated, and what a Mac found.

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
- **New tests**, `tests/nonce_wipe.rs`, x86-64 and, since section 8, 64-bit ARM: the passkey's and the identity's fail without the fix and pass with it, in dev and in release (ARM Linux: in release only). fmt clean; clippy `-D warnings` clean.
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
- Registers, the heap, and anything the kernel saved. arm64 and other calls that hold keys: section 8.
- Signing outside the core, by reading. Swift: `Identity.swift` (Secure Enclave, or CryptoKit in software), `SshAgent.swift` (the same two). Android: `Keys.kt` (Keystore). Desktop:
  `SoftKeys.kt` (Java's `SHA256withECDSA`, in software), and the TPM and Windows keys. Passkeys are signed by the core in all apps (`passkeyAssert`).
- More stack: these calls now need about 99 KB where they used 4 to 5 KB. No thread that small was looked for in the apps.

## 8. Key bytes on arm64

2026-12-26. A Mac run (`reports/handoff/mac/blood-core-mac.md`, row 4) found 8 bytes of the passkey's **signing key** 135 bytes below the call, after `Passkey::assert` with the patch and a
16 KiB wipe, 20 of 20. Taken here as a finding of its own.

**Result: those bytes were the scanner's own copy, not the core's.** Shown on ARM Linux; on the Mac it is a strong inference until the run below. The patch's source is unchanged.
**But three other calls do leave pieces of long-term keys**, on ARM and on x86-64. They are not in the patch.

### The 8 bytes

`qemu-aarch64` 8.2.2, the setup of `linux-arm64.md`, LTO release, patched core. "Apple" is the same Linux program compiled with `-C target-cpu=apple-m1`, which is what Rust uses for Macs.

| scanner `core`, `Passkey::assert` | generic ARM | Apple |
|---|---|---|
| as the Mac had it: reads the key into a `SigningKey` before the run | nothing | **8-byte pieces of the key, 20 of 20** |
| the same, the key read after the run | not run | nothing |
| the same, the passkey also made on another thread | not run | nothing |

- **Seen directly:** just before the call, registers `x23` and `x24` already held bytes 16 to 23 and 24 to 31 of the scanner's key. The pieces found were those same two. A function that is called
  saves such registers on the stack before it uses them, so the scanner's copy lands in the area it then searches.
- **Which function, and when:** any callee that saves `x23` and `x24`, before or after the wipe. The machine code of `Passkey::assert` starts by saving them and never loads the key itself: only the closure inside `off_the_stack` does.
- **Why the wipe does not remove it on the Mac (inferred):** 135 bytes below the call is in the frame of the scanner's own closure, which calls the wipe. A wipe clears only what is below its caller. In the ARM build
  here that closure's frame is 480 bytes, and the core's frames lie below it.
- **A gap in the helper, harmless here:** `overwrite` starts 40 bytes below its caller's frame. On ARM those bytes hold registers saved for `assert`, which has no key in them, and nothing of the closure's own. Read in this one build.
- The 16 bytes seen on x86-64 (section 7) were the same mistake. It was mended in `fix` but not in `core`, which is what the Mac ran: my omission. Both now make keys on another thread and read them after the run.

### The three signing calls, with the mended scanner

`results/fix2-*`, 20 keys each, longest run / places. The outputs' digests are the same in all six runs, and equal to section 7's.

| | generic ARM | Apple | x86-64 |
|---|---|---|---|
| `Passkey::assert` before: nonce; key | 32 / 2; 32 / 8 | 32 / 2; 32 / 6 | 32 / 7; 32 / 4 |
| `SoftwareIdentity::sign` before: nonce; key | 32 / 2; 8 / 5 | 32 / 2; 8 / 4 | 32 / 5; 8 / 2 |
| `sign_retirement` before | nothing | nothing | nothing |
| **all three, after** | **nothing** | **nothing** | **nothing** |

### Other calls that hold a long-term key: three leave pieces

> **Corrected in section 9:** `sign_share`, `cosign` and, on ARM, `public_key_cose` leave the WHOLE secret. In another build of the same code the pieces below lie elsewhere or are missing.

The same with and without the patch, which does not touch them; numbers are of the patched tree. None of these is whole; every run is 8 bytes or more of the scalar as limbs.

| call | generic ARM | Apple | x86-64 |
|---|---|---|---|
| `Passkey::create` (the new passkey's key, 32 bytes) | **25 / 4** | **24 / 2** | **24 / 6** |
| `Passkey::register` (the same key) | **8 / 1** | **16 / 2** | nothing |
| `frost::commit` (this device's share of an SSH key, 32 bytes) | **8 / 3** | **17 / 4** | **25 / 1** |
| `partial_unlock` (this device's P-384 share) | nothing | nothing | nothing |
| `VaultPublic::create` (the retire key) | nothing | nothing | nothing |

- The last two are inside `off_the_stack` already. The first three are not, by reading. `frost::sign_share` and `cosign` load the same share and are not either: **not measured**.
- One SSH share alone does not sign; two devices are needed.
- **Recommended, not done:** the same helper round `Passkey::create`, `Passkey::signing_key`'s callers (`register`, `public_key_cose`, `public_key_spki`), `frost::commit`, `sign_share` and `cosign`, as a second patch.

### The patch

Source as before. The test now runs on ARM too, and its control is mended: the compiler could put the control's copy where the search does not look, which is probably why it failed on the Mac in dev.

| `nonce_wipe.rs`, three tests | without the fix | with it |
|---|---|---|
| x86-64, dev and release | control passes, 2 fail | 3 pass |
| ARM Linux, both kinds, release | control passes, 2 fail | 3 pass |
| ARM Linux, both kinds, dev | **3 pass: it shows nothing there** | 3 pass |

The whole suite was not run again: only this test file differs from what section 7 counted. It was not run on ARM.

### For the Mac session

```
cd harness-nonce-residue/core      # its vulti-core pointed at a scratch tree with vulti-stack.patch, as before
cargo run --release                # Passkey::assert: expected "nothing" in the last three blocks
cargo test -p vulti-core --test nonce_wipe            # in the patched tree, dev; and again with --release
```

If key bytes are still there, the explanation above is wrong for macOS. Then: `fix`, by `tools/fix.sh`, as `nonce-residue-fix` and `nonce-residue-fix keys`; and which registers hold key limbs just before the call.

### For the cryptographer

Vulti's long-term scalars pass through plain values in the Rust crates, and each call can leave pieces of them in dead stack. `off_the_stack` removes what was looked for wherever it is used, and the calls above are
where it is not. Please judge whether pieces of 8 to 25 bytes of a P-256 key, or of one FROST share, need treating as urgently as a whole nonce. Reading them takes access to the process's memory. What the pieces would allow was not worked out.

### Run, read, not checked

- **Run:** ARM Linux under emulation and x86-64 Linux, release; `nonce_wipe.rs` in dev too.
- **Read:** the machine code of `assert`, `run` and `overwrite` in one Apple-kind build; which calls use the helper.
- **Not checked:** macOS and iOS themselves, real ARM processors, `sign_share`, `cosign`, `public_key_cose` alone, reshare and DKG, the ML-DSA and ML-KEM keys, pieces under 8 bytes, registers, the heap.

## 9. The second patch: calls that load a key

`rust-nonce-residue/vulti-stack-keys.patch`, two commits, `git am` after `vulti-stack.patch`. Same terms: for review, on no branch. The same helper round `Passkey::create`'s key,
`Passkey::public_point` (which `register`, `public_key_cose` and `public_key_spki` use), `frost::commit`, `sign_share` and `cosign`. No primitive, nonce, derivation or format changes; the order in which
random bytes are drawn is the same. One change of shape: `sign_share` lends its nonces to the wrapped part, because a move would leave a copy above the wipe.

Longest run in bytes / places, of 32; LTO release, 20 keys each, `results/fix3-*`. Before is `3f6bfc16`.

| | x86-64 | generic ARM | Apple | after, all three |
|---|---|---|---|---|
| `Passkey::create`: the key | 24 / 3 | 24 / 3 | 24 / 2 | nothing |
| `register` | nothing | nothing | 16 / 1 | nothing |
| `public_key_cose` | nothing | **whole / 1** | **whole / 1** | nothing |
| `public_key_spki` | nothing | nothing | 16 / 1 | nothing |
| `frost::commit`: the share | nothing (25 / 1 in section 8's build) | nothing (8 / 3) | nothing (17 / 4) | nothing |
| `frost::sign_share` | **whole / 2** | **whole / 2** | **whole / 2** | nothing |
| `frost::cosign` | **whole / 2** | **whole / 2** | **whole / 2** | nothing |

So one device's whole share of an SSH key stays after each SSH signature. One share alone does not sign. The three calls of the first patch stay clean.

- **Unchanged:** 200 fixed seeds of `create` and `register` give one digest in all six runs, and so do section 7's three. The FROST calls draw from the system, so there is no digest: each run's
  two shares were combined into a signature, which `aggregate` checks.
- **Tests**, `tests/key_wipe.rs`, five and a control. With only the first patch: x86-64, 4 fail in dev and 3 in release; both ARM kinds, 4 fail in dev and in release. The one of `commit` never failed. With both: all pass
  everywhere, dev and release. fmt and clippy clean.
- **The whole suite, both patches,** passed / failed / ignored: dev 640 / 2 / 15, release 649 / 0 / 8. That is section 7's 634 and 643 and the six of `key_wipe.rs`. The two dev failures are the same two of
  `protocol_wipes`, there without any patch.
- **Cost: small, and not measured well.** The machine's speed drifted while this ran: single rounds of the same program differ by up to a factor of two. Least of 14 alternating rounds, microseconds, before and with both
  (`results/fix3-time.txt`): `create` 32.0 and 33.4; `register` 92.1 and 96.8; `commit` 185.1 and 183.6; `cosign` 544.0 and 546.8; `commit` with `sign_share` 554.2 and 545.7. A wipe took 0.3 to 3 in section 7.
- **Not run on ARM:** the rest of the suite. **Not looked for:** the FROST nonces themselves; reshare and DKG. macOS and iOS: not run.
- `cosign` now wipes three times, once of its own and once for each round it calls.

For the Mac, both patches in a scratch tree of `3f6bfc16`:

```
git am vulti-stack.patch vulti-stack-keys.patch
cargo test -p vulti-core --test nonce_wipe --test key_wipe        # and again with --release: all pass
git checkout HEAD~2 -- crates/vulti-core/src      # the second patch's source away, its tests kept
cargo test -p vulti-core --test key_wipe                          # expected: some fail
git checkout HEAD -- crates/vulti-core/src
cargo test -p vulti-core --release                                # the whole suite
```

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
