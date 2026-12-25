# XChaCha20-Poly1305 and HKDF-SHA256 in Blood (experiment, 2026-12-25)

**Result: it works. Blood and the Rust crates Vulti uses gave the same bytes
in every one of 2,500,000 comparisons (0 mismatches), all published vectors
pass on both sides, and on this Mac the Blood version is about as fast as
Rust at 64 bytes and about 3.7 times faster from 64 KiB up.** Nothing here
ships; nothing was committed.

What is new code is small: HChaCha20 (the 20 ChaCha rounds over key and
nonce) and the split of the 24-byte nonce. The ChaCha20 stream, Poly1305, the
constant-time tag comparison, HMAC and HKDF are Blood's own `std.crypto`,
which this experiment calls and did not audit.

Note for the owner: the standing rules for this repo (RULES.md) say agents
never write a cryptographic primitive. This task asked for exactly that, as
an experiment in new folders. It stayed inside them and touches no shipped
code, wire format or stored data.

## Speed against Rust (2026-12-25, Linux x86-64, BLOOD-SPEED.md)

**Libraries.** Everything in this section and the checks that go with it link
the static archive (`--emit staticlib`), never a cdylib, so the two back ends
are two. SHA-256 of `blood/xchacha` as it is now, x86-64-v3, first 16 digits:
Blood's own LLVM `6d8e2ea288d89de5`, clang 18 `5dda09a97057b189`.

**State: done.** Nothing is over 1.00 but HChaCha20 called alone through C, by
the call.

Machine: this session's Linux x86-64 container (4 vCPU, Intel Xeon), Blood
0.0.22 `--release` for its default processor (x86-64-v3) with **Blood's
built-in LLVM** (`BLOOD_RELEASE_CC` not set), Rust `--release` with `lto =
true`, both called through the same byte-level wrappers, back to back. "Before"
is commit 64c2b4f. Five passes with every other job of this session stopped,
before and after in turn, each timing both sides 15 times. The container's
processor changed speed at times: used are the passes in which Rust's own time
was within 8% of its median (one or more of each five), and the table gives the
median of their medians.

| Operation | Rust | Blood before | Blood after | before / Rust | after / Rust (range) |
|---|---|---|---|---|---|
| 64 seal | 1.72 µs | 298 ns | 289 ns | 0.17 | **0.17** (0.17–0.17) |
| 64 open | 1.68 µs | 274 ns | 268 ns | 0.17 | **0.16** (0.16–0.16) |
| 1024 seal | 2.44 µs | 796 ns | 779 ns | 0.33 | **0.33** (0.32–0.36) |
| 1024 open | 2.39 µs | 761 ns | 752 ns | 0.31 | **0.32** (0.31–0.32) |
| 65536 seal | 57.8 µs | 30.3 µs | 30.4 µs | 0.52 | **0.52** (0.51–0.53) |
| 65536 open | 58.9 µs | 30.3 µs | 30.2 µs | 0.51 | **0.51** (0.50–0.51) |
| 1048576 seal | 912.0 µs | 541.4 µs | 478.1 µs | 0.58 | **0.53** (0.51–0.66) |
| 1048576 open | 911.3 µs | 549.8 µs | 489.5 µs | 0.59 | **0.54** (0.53–0.66) |
| 32 out hkdf | 464 ns | 346 ns | 323 ns | 0.74 | **0.70** (0.69–0.78) |
| 32 out hchacha20 | 100 ns | 118 ns | 112 ns | 1.24 | **1.11** (1.10–1.12) |

What was done: HChaCha20 works on the four rows of its state in Blood's own
vector type (`simd<u32, 4>`, the one `std.crypto` uses for ChaCha20). It is the
language's, not a processor's: the build for old x86-64 processors compiles and
passes too. The state is never in memory, so there is nothing of it to wipe.
The rest is `std.crypto`'s.

**What is over 1.00, and why:** HChaCha20 alone. A call through C that is
refused at once for the length of its key takes 14 to 16 ns (29 in a slow
pass); without it the ratio is 0.93 to 0.96 in the five passes. Inside Blood
(`seal`, `open`) there is no such call.

**Reruns after the last change:** Blood tests 12 of 12, dev and release, and in
the build for plain x86-64; differential 1,000,000 comparisons on each of two
seeds, 0 mismatches, 5 of 5 vector tests; four broken copies, two in the new
code, all caught. Built with clang: 1,000,000 comparisons, 0 mismatches.

**Constant time.** Read in `vx_hchacha20` (the function is inlined there) in
three builds: the default one, plain x86-64, and clang's for the default
processor. One branch in the rounds, their count. The only vectors stored on
the stack are zeros and the result, which the caller wipes: the state stays in
registers. `harness-ct` runs this file's copy in `blood/keys` under valgrind
and looks for what it leaves: `keys.md`.

The signature of `hchacha20` did not change.

## What was written

| File | Lines | What |
|---|---|---|
| `blood/xchacha/xchacha.blood` | 161 | `hchacha20`, `seal`, `open`, `hkdf`, `hkdf32` |
| `blood/xchacha/seam.blood` | 72 | the same as C functions: `vx_hchacha20`, `vx_seal`, `vx_open`, `vx_hkdf` |
| `blood/xchacha/xchacha_tests.blood` | 266 | 12 Blood tests |
| `blood/xchacha/package.blood` | 12 | the package |
| `harness-xchacha/` (Rust, its own crate with an empty `[workspace]`) | 695 | reference, differential test, vector tests, benchmark, size programs, `build-blood.sh` |

Shapes, taken from Vulti's core (`blob.rs`, `vaults.rs`, `vault.rs`
`seal_local`, and `crypto-seam`'s `vc_xchacha_seal/open`):

- sealed = nonce (24) ‖ ciphertext ‖ tag (16), so 40 bytes more than the
  plaintext; aad is the caller's.
- `open` of fewer than 40 bytes is `Malformed`; a wrong tag is `Decrypt`, and
  then the whole output room is zero.
- `hkdf(salt, ikm, info, okm)` is `Hkdf::<Sha256>::new(salt, ikm).expand(info, okm)`;
  an empty salt is `None`. More than 8160 bytes is refused and nothing is written.

One difference from the seam it would replace: `seal` takes the nonce from the
caller. The seam draws a random one itself. A replacement needs a random
source on the Blood side; this experiment did not add one.

## Tests in Blood: 12 of 12 pass

`blood test` (native, dev) and `blood test --release`: 12 passed, 0 failed.

- HChaCha20: the draft's vector (§2.2.1); output changes with key and nonce.
- XChaCha20-Poly1305: the draft's vector (§A.3.1), sealed and opened.
- HKDF: RFC 5869 cases 1 to 3; no salt equals 32 zero bytes; lengths 0, 33,
  8160; 8161 refused with the buffer untouched.
- Tamper, at plaintext lengths 0, 1, 15–17, 63–65, 127–129, 255–257, 16383,
  16384, 16385 and 1 MiB, with several aad lengths: one bit changed in the
  key, in the nonce (four positions, both halves), in the aad (also one byte
  longer and shorter), in the ciphertext (first and last byte), in the tag
  (first and last byte), and the sealed data cut by one byte. Each is
  refused, and the output room, filled with `0xa5` beforehand, is all zero
  afterwards.
- Too-short input and too-small room are refused before anything is written.

The vectors were typed from memory. Each is also checked against the Rust
crates in `harness-xchacha/tests/vectors.rs`, where the Rust side must
produce the same bytes; all match.

Under the VM engine (`blood test --engine vm`) 8 pass and 4 are refused with
"VM byte cap spent": the tamper tests are too large for it. They run natively.

## Differential test against Rust: 0 mismatches

Rust reference: `chacha20poly1305` 0.10.1, `chacha20` 0.9.1 (its `hchacha`),
`hkdf` 0.13.0, `sha2` 0.11.3, the versions in Vulti's `Cargo.lock`
(align-core); built with `cargo --offline`, resolved from the local cache.
The Blood library is linked statically into the Rust test binary.

Each case draws a random key, nonce, aad (0–300 bytes) and plaintext (0–5000
bytes, one case in eight at a block edge), from a seed and the case number, so
any case replays alone. Five comparisons per case:

| Comparison | Seed `0x56582d5843686132` | Seed `0x2` |
|---|---|---|
| Blood seals, bytes equal Rust's, Rust opens | 200,000 | 300,000 |
| Rust seals, Blood opens | 200,000 | 300,000 |
| Rust-sealed, one random bit flipped: Blood refuses, room zero | 200,000 | 300,000 |
| HChaCha20 | 200,000 | 300,000 |
| HKDF-SHA256 (about a third with no salt) | 200,000 | 300,000 |
| **Mismatches** | **0** of 1,000,000 | **0** of 1,500,000 |

Flipped bits in the first run: 6,393 in the nonce, 139,799 in the
ciphertext, 4,206 in the tag, 25,012 in the key, 24,590 in the aad. The first
run covered 456,948,378 plaintext bytes, 872 empty plaintexts and 3,810 empty
aads. Runtime: about 3 s per 200,000 cases.

Separately, `tests/vectors.rs` (5 tests, pass) compares both directions at
35 lengths from 0 to 1 MiB + 1 with 6 aad lengths each, and checks what the
C functions answer to wrong key and nonce lengths and too-small buffers.

**The tests can fail.** Three deliberately broken copies of the Blood code
(built in the scratch folder, not in the repo) were all caught:

| Broken copy | Blood tests | Differential |
|---|---|---|
| 9 double rounds instead of 10 | 2 of 12 fail | 6,000 mismatches in 2,000 cases (seal, open and HChaCha20 of every case) |
| last 8 nonce bytes at the wrong place | 1 of 12 fails (the draft vector only) | fails from case 0 (seal and open) |
| accepts a bad tag on an empty plaintext | 5 of 12 fail | fails, first at case 392 ("blood answered 0 to a flipped bit") |

(The last two were run on 20,000 cases before the mismatch counter counted
past 50, so their totals were not recorded.)

The second row matters: Blood's own round-trip tests cannot see a nonce laid
out wrongly, because seal and open agree with each other. Only the published
vector and the comparison with Rust catch it.

## Constant time and wiping: what the machine code shows

Checked by disassembling the optimized (`--release`) arm64 static library.

**HChaCha20** (`xchacha.hchacha20`, 140 instructions):

- One conditional branch in the whole function: the round counter
  (`subs x8, x8, #1; b.ne`), which counts from the constant 10.
- No calls. No table lookups: the only loads are the key and nonce words at
  fixed offsets. The round body is exactly 32 `add`, 32 `eor`, 32 `ror` with
  constant rotation amounts.
- So nothing in it branches on, or indexes by, key or nonce.

**Seal and open** (the code written here, inlined into `vx_seal`/`vx_open`):
the conditional branches are on the key length, the sealed length, the size
of the room, the result that `std`'s open returns (tag good or bad, which is
the public outcome) and the runtime's own state flag. None is on a byte of
key, nonce, plaintext or tag.

**Wipes** (read in the machine code of `vx_open`): the subkey and the copy of
the key are overwritten with zeros on every path to `ret`: success, too long,
wrong tag. On a wrong tag the room is cleared with a real `bzero` call.

Three things to know:

1. **HChaCha20's state never reaches memory, so its wipe wipes nothing.** The
   compiler keeps all 16 state words in registers. The `volatile_zero_slice`
   in the source becomes 16 zero stores to a stack slot that never held the
   state. No state is left in memory, which is good; but the registers still
   hold state words at return, and Blood offers no way to clear them. Rust's
   `zeroize` cannot either.
2. **A trap skips the wipes.** Blood runs `defer` on return and on failure,
   not on a trap (`blood guide effects`). No trap was seen in 2.5 million
   cases, and the code has no arithmetic that can trap on a valid call, but
   it is not proven impossible.
3. The 12-byte nonce and the nonce copy are not wiped. They are public.

**Not checked:**

- `std.crypto`'s ChaCha20, Poly1305, tag comparison, HMAC and HKDF were not
  disassembled or reviewed. Their documentation says the tag comparison is
  constant time and that state is wiped; this report takes that on trust.
- No timing measurement (statistical tests with chosen inputs) was run. The
  evidence is the instruction listing only.
- Only arm64 macOS was built. Other targets may compile differently.
- The arm64 data-independent-timing bit (DIT) is not set by this code; nor
  does the Rust crate set it.
- Wiping was verified by reading machine code, not by inspecting memory after
  a call.

## Speed on the Mac, before the speed work

Apple M5 Max, macOS 26.6, release builds, Rust with `lto = true` as Vulti's
release profile. Median of 15 runs, each run timing both sides back to back;
three full repetitions agreed within 5%. Both sides do the full per-message
work (HChaCha20, then ChaCha20-Poly1305, 20-byte aad). Blood is called
through its C functions.

| Size | Operation | Blood | Rust | Blood time / Rust time |
|---|---|---|---|---|
| 64 B | seal | 275 ns | 261 ns | 1.05 |
| 64 B | open | 271 ns | 275 ns | 0.99 |
| 1 KiB | seal | 688 ns (1,419 MiB/s) | 1,661 ns (588 MiB/s) | 0.41 |
| 1 KiB | open | 636 ns (1,536 MiB/s) | 1,662 ns (587 MiB/s) | 0.38 |
| 64 KiB | seal | 26.1 µs (2,398 MiB/s) | 97.9 µs (638 MiB/s) | 0.27 |
| 64 KiB | open | 26.0 µs (2,400 MiB/s) | 99.1 µs (630 MiB/s) | 0.26 |
| 1 MiB | seal | 416 µs (2,404 MiB/s) | 1,584 µs (631 MiB/s) | 0.26 |
| 1 MiB | open | 405 µs (2,470 MiB/s) | 1,522 µs (657 MiB/s) | 0.27 |
| 32 B out | HKDF | 162 ns | 144 ns | 1.12 |
| — | HChaCha20 alone | 76 ns | 59 ns | 1.28 |

Why Blood wins on large messages: `chacha20` 0.9.1 uses its portable scalar
code on arm64 unless built with `--cfg chacha20_force_neon`, which Vulti does
not set, and Blood's `std` uses vector code. It is a difference of the
libraries underneath, not of the 60 lines written here. The HChaCha20 written
here is 17 ns slower per call than Rust's, a figure that includes the cost of
crossing the C boundary and copying the key.

## Size

Stripped arm64 executables that perform all four operations, against the same
program without them:

| Program | Stripped size | Added |
|---|---|---|
| neither | 302,832 B | — |
| Rust crates | 319,472 B | +16,640 B |
| Blood | 369,584 B | +66,752 B |

Blood's figure includes its runtime, which a program pays once however many
Blood modules it has; the share of the runtime was not separated out. As a
library on its own, the Blood cdylib is 151,344 B.

## Compiler bugs and gaps in std

No compiler bug was hit. The package checked and passed its tests on the
second attempt. Friction, in order of weight:

- **No XChaCha20-Poly1305 and no HChaCha20 in `std.crypto`**, which is why
  this was written at all. `std` has only the 12-byte-nonce form.
- **No way to wipe registers**, and a wipe of a local the optimizer keeps in
  registers silently does nothing useful (point 1 above).
- **Traps skip `defer`**, so wipes cannot be guaranteed on a trap.
- `try f() catch { .. }` is rejected with "no failure reaches this catch";
  the working form is `try { f()? } catch { .. }`. The message does not say so.
- `blood build --emit ir` refused this library package ("expected exactly one
  build entry"), so the IR was not inspected; the machine code was.
- A trapped export returns 0, which is also `vx_open`'s answer for an empty
  plaintext. A caller must read `blood_last_trap_code()` after every call.
- `blood test` leaves a 100 MB compiler store at `blood/xchacha/.blood`,
  untracked and not ignored by git. Do not commit it.
- With the static and the dynamic library in one folder, the linker took the
  dynamic one; `build-blood.sh` now puts them in separate folders.

## Could not verify

- That my memory of the draft's vectors is the draft's text: there is no
  network. They agree with the Rust crates, which is independent evidence
  that they are right, but the document itself was not read.
- Everything under "Not checked" above.
- Behaviour above 5,000 bytes was compared at 35 chosen lengths up to
  1 MiB + 1, not at random lengths. The 256 GiB limit of the block counter
  was not exercised.

## Judgement

**Fit to replace the Rust seam calls `vc_xchacha_seal`, `vc_xchacha_open`,
`vc_hkdf_key` and `vc_hkdf_tag` in the experiment. Not for production.**

For the experiment three things are still missing, none hard: a random nonce
drawn on the Blood side; keys held the way the port holds them now (the seam
keeps keys in Rust behind handles, here the key is bytes in Blood memory,
which changes who can see it); and the same harness run on every other
target the port builds for.

For production the gap is review, not function: `std.crypto`'s ChaCha20,
Poly1305 and HMAC carry all the weight and nobody here has audited them, the
language is pre-alpha, and wipes are not guaranteed on a trap.

## How to rerun

```sh
cd /Users/dev/Dev/Vulti/vulti-blood
export PATH="$HOME/.blood/bin:$PATH" BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1
(cd blood/xchacha && blood test && blood test --release)
harness-xchacha/build-blood.sh
cd harness-xchacha
export CARGO_TARGET_DIR=/Users/dev/Dev/Vulti/vulti-blood/target/m-xchacha
cargo test --offline --release -j 6 -- --nocapture
VX_SEED=0x2 VX_CASES=300000 cargo test --offline --release --test differential -- --nocapture
cargo build --offline --release --bins && $CARGO_TARGET_DIR/release/bench
# one failing case alone:
VX_SEED=<seed> VX_FIRST=<case> VX_CASES=1 cargo test --offline --release --test differential -- --nocapture
```
