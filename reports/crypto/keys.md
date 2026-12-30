# Keys, randomness and PBKDF2 in Blood (`blood/keys`)

Experiment only. Nothing here is fit for production use, and nothing was committed.

## Result

Inside this experiment, symmetric cryptography no longer needs Rust. `blood/keys` gives random bytes, file keys, hex, HMAC, HKDF tags and keys, XChaCha20-Poly1305 seal and open, SHA-256 and PBKDF2, with no Rust library linked. It agreed with Rust on every one of the cases below, on two seeds.

- **Same answers as Rust.** 200,000 seal/open/refuse cases, 200,000 HMAC and HKDF cases, 216,384 hex cases and 2,025 PBKDF2 cases gave 0 mismatches against the Rust crates, and (where it has the operation) against the built crypto-seam library too.
- **A module can switch by changing its namespace.** `blood/blob/blob.blood` compiles and passes its tests against `keys` with 11 lines changed, all of them `blob.cryp.` to `keys.`.
- **Key misuse does not compile.** Forgetting to release, copying, using after release, printing and `==` are all refused by the compiler (14 of 14 cases behave as expected).
- **The wipe is in the machine code and a test can see it.** A key released with its wipe leaves nothing findable; a control copy released without the wipe is found.
- **What still calls Rust:** everything on P-256 (points, hash-to-point, the device key's ECDH, seal to a public key and its opening, ephemeral keys) and handles to keys the app holds. The ECDH answer enters `keys` as bytes through `Shared.from_bytes`.

Two limits to keep in mind: the constant-time review is of one compiler's output on arm64, read by hand; and the memory check cannot see CPU registers or memory the system has already reused.

## Speed against Rust (2026-12-25, Linux x86-64, BLOOD-SPEED.md)

**Libraries.** Everything in this section and the checks that go with it link
the static archive (`--emit staticlib`), never a cdylib, so the two back ends
are two. SHA-256 of the test-mode package the harness links as it is now, x86-64-v3, first 16 digits:
Blood's own LLVM `e53c90727ac4b036`, clang 18 `1d2dd67df80dc321`.

**State: done,** nothing over 1.00; PBKDF2 is level with Rust.

Machine: this session's Linux x86-64 container (4 vCPU, Intel Xeon), Blood
0.0.22 `--release` for its default processor (x86-64-v3) with **Blood's
built-in LLVM** (`BLOOD_RELEASE_CC` not set), Rust `--release` with `lto =
true`, both called through the same byte-level wrappers, back to back. "Before"
is commit 64c2b4f. Four passes with every other job of this session stopped,
before and after in turn, each timing both sides 15 times. The container's
processor changed speed at times: used are the passes in which Rust's own time
was within 8% of its median (one or more of each four), and the table gives the
median of their medians. "Rust" is the crates called directly.

| Operation | Rust | Blood before | Blood after | before / Rust | after / Rust (range) |
|---|---|---|---|---|---|
| hex to key to hex | 84 ns | 170 ns | 61 ns | 2.04 | **0.72** (0.65–0.80) |
| HMAC-SHA256, 64 B | 296 ns | 347 ns | 253 ns | 1.17 | **0.90** (0.90–0.90) |
| HKDF tag (32 B out) | 411 ns | 374 ns | 353 ns | 0.88 | **0.90** (0.89–0.91) |
| HKDF key, then HMAC 64 B | 662 ns | 594 ns | 589 ns | 0.91 | **0.90** (0.87–0.91) |
| seal 64 B (system nonce) | 1.76 µs | 651 ns | 524 ns | 0.36 | **0.30** (0.30–0.31) |
| open 64 B | 1.71 µs | 374 ns | 278 ns | 0.22 | **0.17** (0.16–0.17) |
| seal 1 KiB (system nonce) | 2.44 µs | 1.18 µs | 1.01 µs | 0.46 | **0.42** (0.41–0.42) |
| open 1 KiB | 2.36 µs | 874 ns | 764 ns | 0.37 | **0.32** (0.32–0.33) |
| seal 64 KiB (system nonce) | 58.8 µs | 30.9 µs | 24.1 µs | 0.53 | **0.42** (0.42–0.42) |
| open 64 KiB | 59.6 µs | 30.5 µs | 30.4 µs | 0.51 | **0.52** (0.51–0.52) |
| seal 1 MiB (system nonce) | 955.9 µs | 507.6 µs | 516.9 µs | 0.53 | **0.53** (0.53–0.53) |
| open 1 MiB | 961.0 µs | 511.6 µs | 511.6 µs | 0.53 | **0.56** (0.53–0.62) |
| PBKDF2, 2^10 iterations | 128.3 µs | 123.6 µs | 125.2 µs | 0.98 | **0.99** (0.97–1.04) |
| PBKDF2, 2^20 (an emergency key) | 129.3 ms | 128.0 ms | 127.2 ms | 0.99 | **0.99** (0.96–1.26) |

### The same with inputs that change every call

The table above repeats one key, which the processor can learn
if code branches on them (it did so for ML-DSA, `mldsa.md`). Measured again
with 64 sets of keys, seeds and nonces used in turn, the same on both sides
(`harness/ct`: `vct speed`; the last column is `vct speed-one-input`). Median
of 10 passes of 101 runs, with nothing else of this session running, Blood's
built-in LLVM; the machine changes speed, so the ranges are wide. No row moves
beyond the spread between passes: nothing to correct. Rows not in the table above: SHA-256.
Its first two figures here (1.23, 1.01) were not like for like: Blood got the
data in two parts and Rust in one. The same on both sides, 5 passes:

| SHA-256, Blood / Rust | in two parts | in one part |
|---|---|---|
| 300 bytes | 1.16 (1.15–1.19) | **1.01** (0.99–1.01) |
| 5,000 bytes | 1.01 (1.01–1.01) | **0.99** (0.99–1.00) |

In one part, as `keys.sha256` is called, it is level with Rust. The 0.04 µs more
in two parts at 300 bytes are the call through C and the buffering; which of
the two was not measured.

| Operation | Rust | Blood | Blood / Rust (range) | with one input repeated |
|---|---|---|---|---|
| hex round | 74 ns | 54 ns | **0.76** (0.74–0.93) | 0.80 |
| hmac | 258 ns | 200 ns | **0.78** (0.70–0.82) | 0.79 |
| hmac verify | 264 ns | 202 ns | **0.77** (0.75–0.81) | 0.77 |
| hmac verify wrong | 264 ns | 202 ns | **0.77** (0.76–0.89) | 0.77 |
| same | 68 ns | 62 ns | **0.91** (0.89–1.39) | 0.94 |
| seal | 2.1 µs | 742 ns | **0.35** (0.34–0.43) | 0.35 |
| open | 2.0 µs | 482 ns | **0.23** (0.23–0.28) | 0.24 |
| hkdf tag | 430 ns | 381 ns | **0.90** (0.88–1.04) | 0.89 |
| hkdf key hmac | 636 ns | 546 ns | **0.86** (0.85–0.99) | 0.85 |
| hkdf key open | 2.4 µs | 836 ns | **0.35** (0.35–0.43) | 0.35 |
| pbkdf2 | 11.9 µs | 6.3 µs | **0.52** (0.46–0.59) | 0.52 |
| sha256 | 222 ns | 277 ns | **1.23** (1.18–1.25) | 1.25 |
| seal short | 1.9 µs | 534 ns | **0.29** (0.29–0.32) | 0.29 |
| open short | 1.8 µs | 272 ns | **0.15** (0.15–0.17) | 0.16 |
| seal long | 5.9 µs | 3.0 µs | **0.51** (0.50–0.58) | 0.51 |
| open long | 5.8 µs | 2.5 µs | **0.43** (0.42–0.53) | 0.43 |
| sha256 long | 3.2 µs | 3.2 µs | **1.01** (0.98–1.03) | 1.02 |
| pbkdf2 long | 16.4 µs | 6.2 µs | **0.37** (0.35–0.42) | 0.37 |
| hkdf key hex | 413 ns | 394 ns | **0.95** (0.90–1.08) | 0.92 |

What was done: a key's hex digits are read and written eight at a time, in
words of 64 bits, with no branch and no table (`four_of`, `digits_of`; a Blood
test tries every byte in every place). It was one digit at a time. HMAC, HKDF,
PBKDF2, sealing and opening are `std.crypto`'s; HMAC's row was slow by the hex
of its key. HChaCha20 follows `blood/xchacha`.

Left out of the table are drawing random bytes and a new file key: the crates'
side of the benchmark has nothing to set beside them. PBKDF2 is `std.crypto`'s
and was not touched; its ratio is 1 but for noise (the 1.26 is one pass).

**A leak closed on the way.** `reports/crypto/linux-ct-primitives.md`, finding
1: in the build for old x86-64 processors, writing a key as hex branched on its
digits. The new code has no such branch: the taint run no longer reports it.

**Reruns after the last change:** Blood tests 21 of 21, dev and release (one
new). Both seeds: 216,384 hex cases, 200,000 HMAC and HKDF cases, 200,000 seal,
open and refuse cases, 50,000 of random bytes and SHA-256; one seed: 2,020 of
PBKDF2; 0 mismatches in each; vectors pass. Six broken copies, three of them in
the new hex code, all caught. Built with clang: the same differential, vectors
and PBKDF2 test files, 0 mismatches.

**Constant time**, both x86-64 builds: valgrind reports three functions: is the
text 64 hex digits at all, is the tag right, twice (`Key.from_hex`,
`vk_hmac_verify` and std's opening). No division but in the runtime, on sizes.
With clang, both processors: the same three (`harness/ct/accepted/keys.txt`);
its code was not read.

**Residue:** unchanged, by the same count as before the change (whole copies
and 8-byte words).

Not rerun: `tests/random.rs` and `tests/wipe.rs` call macOS functions and do
not link on Linux. `Key.release` did not change, but **the memory scan for a
released key needs a run on the Mac.**

## What was built

All files are new. Nothing existing was edited; `blood/xchacha/` was only read.

| File | Lines | What it is |
|---|---|---|
| `blood/keys/keys.blood` | 319 | Key types and every operation |
| `blood/keys/rng.blood` | 58 | Random bytes from the system; the seam a test replaces |
| `blood/keys/pbkdf2.blood` | 46 | PBKDF2 as `emergency.rs` uses it |
| `blood/keys/xchacha.blood` | 161 | Generated copy of `blood/xchacha/xchacha.blood` |
| `blood/keys/seam.blood` | 241 | 15 C exports (`vk_*`) for the harness |
| `blood/keys/keys_tests.blood` | 439 | 20 Blood tests |
| `blood/keys/stream_tests.blood` | 76 | Deterministic stream and failing generators (test builds only) |
| `blood/keys/package.blood` | 9 | Package file |
| `harness/keys/src/lib.rs`, `src/scan.rs` | 788, 117 | Bindings, the Rust reference, the memory scan |
| `harness/keys/tests/*.rs` (6 files) | 1,202 | differential, pbkdf2, random, release, vectors, wipe |
| `harness/keys/src/bin/*.rs` (5 files) | 201 | Speed and size programs |
| `harness/keys/testmode/` | 158 | Test-mode exports (`vkt_*`) |
| `harness/keys/nocompile/` (14 files) | 118 | Programs that must not compile |
| `harness/keys/switch/` | 43 | The blob switch test |
| `harness/keys/*.sh`, `build.rs` | 133 | Build, sync, nocompile and switch scripts |

The Blood package is 1,349 lines, of which 834 are source and 515 are tests.

## Randomness

**The call.** `blood/keys` calls `getentropy` directly, in steps of at most 256 bytes. The release library imports `_getentropy` and no other random source. At run time the symbol resolves to `getentropy` in `/usr/lib/system/libsystem_kernel.dylib`, which is a bare system call (number 500) with no user-space generator in front of it.

**Short reads.** It cannot short-read. `getentropy` fills the whole buffer and returns 0, or returns -1. A request over 256 bytes is refused whole (measured: 256 bytes answers 0, 257 answers -1 with errno 22), which is why the code steps.

**Failing closed.** Any non-zero answer zeroes the whole output buffer and raises an error (code -121). No fallback exists. Tests cover a generator that always fails and one that fails part-way.

**No copies.** Bytes go straight into the caller's buffer. Blood's own `std.sys.Random` was not used because it returns a new `Vec<u8>`, which is freed without a wipe.

**The test seam.** Operations ask a service `Vc` for entropy. The release build provides only the system layer. The deterministic stream (crypto-seam's: the seed, then SHA-256 of seed and counter) lives in a `*_tests.blood` file, which Blood leaves out of builds, and is copied into a separate package under `target/` for the test-mode library. `tests/release.rs` checks that the release library has 15 exports, none of test mode, and no stream symbols.

**Sanity on the real source.** 1,000,000 draws of 32 bytes: 0 repeats, 0 all-zero, 127,997,393 ones of 256,000,000 bits (-0.33 deviations), worst single bit place 2.88 deviations, byte-value chi-square 242.1 (255 expected). Also 100,000 new file keys and 20,000 sealing nonces with no repeat. This proves the plumbing works; it says nothing about the quality of the system's generator.

## Key custody

- `Key` (a file key or a derived key) and `Shared` (an ECDH answer) are linear types whose 32 bytes sit in Blood's heap, with private fields.
- `release` wipes, then frees. There is no other way to end one.
- `KeyRef` is a borrowed view used for operations. The compiler refuses to let it outlive its key.
- A derived key is marked not exportable: asking for its hex gives the same error as crypto-seam (-104).
- Comparison is only `KeyRef.same` and `KeyRef.verify`, both over `std.crypto.ct_eq_fixed`.

The operations mirror `blood/cryp/cryp.blood` with the same error values: `random`, `Key.random_file_key`, `Key.from_hex`, `KeyRef.put_hex`, `KeyRef.hmac`, `KeyRef.verify`, `Shared.tag`, `Shared.key`, `KeyRef.seal` (draws its own 24-byte nonce), `KeyRef.open`, `sha256` and `Hash`.

**What does not compile** (`harness/keys/nocompile.sh`, 14 of 14 as expected; one control compiles):

| Mistake | Compiler's refusal |
|---|---|
| Forgetting release; forgetting it on an error path; forgetting a `Shared` | `linear_not_consumed` |
| Cloning a key | `not_copyable` |
| Copying by move, use after release, double release | `use_after_move` |
| Using a `KeyRef` after its key is released | `live_view` |
| Returning a `KeyRef` past its key | `live_view`, `view_escapes` |
| Printing a `Key` or `KeyRef`, `dbg`, `==` | `trait_impl` |

Not tested: reading the private fields from another package.

**Switching a module.** Two things differ from `cryp` beyond the namespace. An export must provide `keys.Os` and `keys.System` instead of needing `blob.cryp.Vc`, because Blood does not let a layer implement an extern service. And `Hash.update` takes its hash as `mut`.

## PBKDF2

`keys.pbkdf2.stretch` is PBKDF2-HMAC-SHA256 with a count given as a power of two, over Blood's `std.crypto.pbkdf2_hmac_sha256_into`. The standard library wipes its HMAC states; the harness export wipes its own 32-byte result on every return path.

- Five published vectors pass on Blood and Rust. A sixth, at 2^24, was checked on the Rust loop only.
- At 1, 2, 1,000 and 2^20 iterations Blood equals Rust.
- 2,000 random cases at reduced counts (340,780 iterations in all; 664 with passphrases over 64 bytes): 0 mismatches.
- 20 random cases at the real 2^20 with 16-byte salts: 0 mismatches.

The Rust reference is the loop from `emergency.rs`, copied verbatim, and a second one over the `hmac` crate.

## Differential results

Deterministic stream on both sides, default seed `0x564b2d4b65797331`; a second seed (`0x1234abcd9876`) gave 0 mismatches as well.

| Test | Cases | Mismatches |
|---|---|---|
| Seal, open, refuse (drawn nonces included) | 200,000 each, 458,002,258 plaintext bytes, plus 25,000 new key + seal | 0 |
| HMAC, verify right tag, verify wrong tag, HKDF tag, HKDF key | 200,000 each | 0 |
| HKDF key opens what Rust sealed | 25,000 | 0 |
| Hex accept/reject (odd length, non-hex, wrong size, either case) | 200,000 random + 16,384 exhaustive (every byte value at every place) | 0 |
| Stream, new file key, SHA-256, key comparison | 50,000 each | 0 |
| PBKDF2 | 2,000 reduced + 20 at 2^20 + named counts + vectors | 0 |

Refusals in the seal test were bit flips in the nonce (6,526), ciphertext (140,010), tag (4,208), key (24,933) and associated data (24,323).

Test counts: 20 Blood tests (pass in dev and release), 22 Rust harness tests in 6 files, 14 no-compile cases, 2 switch tests.

**The harness can fail.** Seven deliberately broken copies were built in scratch, not in the repo:

| Break | Outcome |
|---|---|
| Hex accepts `G` | Caught: 636 mismatches |
| Random failure swallowed (zeros returned) | Caught: `no_random_is_an_error` fails |
| HKDF label dropped | Caught: 84,267 mismatches |
| PBKDF2 one iteration too many | Caught: vectors and 989 random cases fail |
| Wipe removed from `Key.release` | Caught: the memory scan finds the key |
| Nonce drawn one byte short | Caught: 44,824 mismatches, first difference at byte 23 |
| HKDF salt of 32 zero bytes instead of none | Not caught, correctly: RFC 5869 defines the two as the same |

## Wiping

**By disassembly** (optimized arm64, release library):

- `Key.release` and `Shared.release` have one path for a 32-byte key: a call to `bzero` over the buffer, then Blood's free. The only branches skip an empty buffer.
- `Key.from_hex` zeroes the 32 decoded bytes before freeing them on its failure path.
- `expand` (HKDF) zeroes the intermediate key on the stack before each of its three returns.
- `KeyRef.open` zeroes its derived subkey and nonce on every return, and zeroes the output on a failed tag.
- The PBKDF2 export zeroes its stack result on all four returns.
- The random export zeroes the caller's buffer when `getentropy` fails.

**By a memory check.** `tests/wipe.rs` scans every readable, writable, resident page of the process for a key, and for each 8-byte quarter of it. Blood does let this be verified, with limits:

- While held, a file key or derived key is in memory exactly once, on the heap, never on the thread's stack.
- After each operation and release: 0 hits for the file key, subkey, HKDF intermediate key, derived key, shared secret and PBKDF2 result.
- Controls prove the scan can see a miss: a key released without its wipe is found (2 of its 4 quarters; Blood's allocator overwrites the rest with its own bookkeeping), a heap buffer freed unwiped is found, and a live stack array is found.
- Two blind spots. A stack array left unwiped after its function returns was found in one run and not in another, so the scan cannot prove stack wipes; those rest on the disassembly. Memory freed by the system's own `malloc` is zeroed by macOS, so the scan says nothing there, but Blood's key buffers do not go through it.

An earlier attempt to hook the system's `free` was removed: Blood's allocator never calls it for key buffers, so the hook could prove nothing.

## Constant-time findings

Read from the disassembly of the release library. No timing measurements were made.

| Function | Conditional branches on secrets | Division | Secret-indexed loads |
|---|---|---|---|
| `Key.from_hex` (digit decoding) | None. Digits decode with `csel`/`cset`; the one result branch comes after all 32 bytes | None | None, no table |
| `KeyRef.put_hex` (digit encoding) | None, `csel` only | None | None, no table |
| `KeyRef.same`, `KeyRef.verify` (`ct_eq_fixed`) | None. Branches are on lengths and loop counters | None | None; loads are indexed by the counter |
| `expand`, `hmac_sha256_into`, `hkdf_sha256_expand_core` | None. Branches are on lengths | None | None |
| `KeyRef.seal`, `KeyRef.open`, `xchacha.split` | None. The only data-dependent branch is on the final tag verdict | None | None |
| `pbkdf2_hmac_sha256_into` | Not read line by line | None | Not checked |

The library has 18 division instructions, all in the allocator and unwind code, none in a cryptographic function. Length-dependent branches leak lengths, as in Rust. `from_hex` reveals whether the text was valid, not which digit was wrong.

## Speed and size on the Mac, before the speed work

Release builds, median of 15 runs, Apple silicon. Each side does the whole operation: key from hex, the operation, key released. "Rust seam" is the crypto-seam library with its handles.

| Operation | Blood | Rust crates | Rust seam | Blood / crates |
|---|---|---|---|---|
| Hex to key to hex | 137 ns | 59 ns | 153 ns | 2.33 |
| HMAC-SHA256, 64 B | 239 ns | 162 ns | 1,030 ns | 1.48 |
| HKDF tag | 221 ns | 179 ns | 1,369 ns | 1.24 |
| HKDF key, then HMAC | 536 ns | 353 ns | 2,666 ns | 1.52 |
| 32 random bytes | 1,584 ns | n/a | 1,509 ns | n/a |
| New file key as hex | 2,474 ns | n/a | 2,530 ns | n/a |
| Seal 64 B | 1,917 ns | 471 ns (no system call) | 3,122 ns | n/a |
| Open 64 B | 599 ns | 446 ns | 572 ns | 1.34 |
| Seal 1 KiB | 3.0 µs | 3.5 µs | 5.3 µs | 0.87 |
| Open 1 KiB | 1.1 µs | 3.5 µs | 3.7 µs | 0.33 |
| Seal 64 KiB | 42.3 µs | 172.1 µs | 172.8 µs | 0.25 |
| Open 64 KiB | 48.6 µs | 159.2 µs | 158.4 µs | 0.31 |
| Seal 1 MiB | 1.3 ms | 4.9 ms | 5.0 ms | 0.26 |
| Open 1 MiB | 1.2 ms | 2.7 ms | 2.8 ms | 0.44 |
| PBKDF2, 2^10 | 57.4 µs | 52.3 µs | n/a | 1.10 |
| PBKDF2, 2^20 (an emergency key) | 66.1 ms | 59.0 ms | n/a | 1.12 |

Blood is slower on small operations and about 3 to 4 times faster on bulk sealing. The Rust crates were built with the workspace's default flags, so the bulk gap may partly be build settings rather than the code. A system random draw costs about 1.5 µs on either side and dominates small seals.

**Added binary size** (a program doing every operation once, stripped, against the same program doing none):

| Build | Stripped size | Added |
|---|---|---|
| No operations | 302,816 B | |
| Rust crates | 319,392 B | 16,576 B |
| Blood | 486,960 B | 184,144 B |

Blood adds about 11 times as much, most of it its runtime and allocator. The static library is 661,808 bytes; as a dynamic library, 218,205 bytes.

## Compiler bugs and standard-library gaps

None produced a wrong answer; each cost a workaround.

- A layer cannot implement an `extern service`, and an export may only need extern services. So exact namespace compatibility with `cryp.Vc` is not possible; exports must provide two layers.
- `std.sys.Random` returns a `Vec<u8>` that is freed unwiped, and has no fill-into-buffer form.
- Files named `*_test.blood` or `*_tests.blood` are left out of builds silently. Useful for the seam, but a file misnamed by accident vanishes without a message.
- A `let` in a layer with a nested generic call is rejected (`unsupported construct: layer_step`); a closure passed to `with_mutex` cannot change the caller's locals.
- `?` on a call that cannot fail is a type error, so signatures carry `fails` rows they never raise to stay compatible with `cryp`.
- A `view Vec<u8>` field cannot be used as `[u8]`.
- `blood/xchacha` takes its key as `[u8; 32]`; a key held in a `Vec` needs `[u8]`, hence the generated copy with four signatures changed (`sync-xchacha.sh --check` keeps it in step).
- No standard hex codec is constant-time; the one here is hand-written.

## What could not be verified

- Constant time on anything but this compiler's arm64 output, and not by measurement.
- That no key byte lingers in CPU registers, or in stack memory after return, beyond what the disassembly shows.
- PBKDF2 internals for constant time (read only for divisions).
- The 2^24 PBKDF2 vector on Blood (run on the Rust loop only).
- Cross-package access to the key types' private fields.
- Platforms other than macOS on arm64, including where `getentropy` differs.
- The quality of the system's random generator.
- The crypto-seam library used as second reference was built earlier, not rebuilt here.

One leftover: `target/m-keys/pkg-testmode/seam_test.blood` is a stale build file that Blood ignores. It was left in place because a safety check declined the cleanup command.

## Judgement

**Can `blood/cryp`'s Rust seam be dropped for symmetric operations?** Inside the experiment, yes. Random bytes, file keys, hex, HMAC, HKDF, XChaCha20-Poly1305, SHA-256 and PBKDF2 all run in Blood with byte-identical results and the same errors, and `blob` switched with a namespace change.

**What would still call Rust:**

- P-256: `point`, `hash_to_point`, the device key's ECDH, sealing to a public key and opening it, `ephemeral_of`.
- Keys the app holds by handle (`Key.into_handle`, `KeyRef.of`), including the Secure Enclave device key.
- So the ECDH answer still arrives from Rust, as bytes, into `Shared.from_bytes`, which wipes its source.

**Fitness.** Never production. The cryptographic cores are Blood's unaudited standard library on a 0.0.x compiler, constant-time behaviour rests on reading one build's output, and the binary cost is about 184 KB against Rust's 17 KB.

## How to run

```sh
harness/keys/build-blood.sh
cd blood/keys && blood test && blood test --release
harness/keys/nocompile.sh
harness/keys/switch-blob.sh
cd harness/keys && CARGO_TARGET_DIR=../target/m-keys cargo test --offline --release -j 6 -- --nocapture
../target/m-keys/release/bench
```

`VK_SEED`, `VK_FIRST` and `VK_CASES` replay a single case; every mismatch prints the line that does.
