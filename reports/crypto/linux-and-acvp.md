# The primitive ports on Linux x86-64, and NIST's ACVP vectors

EXPERIMENT, 2026-12-25. Nothing here ships and no cryptographer has reviewed
any of it. No port and no Rust was changed.

## State

**Done**

- **NIST ACVP: every applicable case passes on both sides.** ML-KEM-768: 167
  of 167 cases for Blood and for libcrux. ML-DSA-65: 235 of 235 for each. 210
  ML-DSA-65 cases do not apply (pre-hash and external mu).
- **Linux x86-64: `keys`, `mlkem`, `mldsa`, `frost`, `p256`, `p384` build and
  match Rust with 0 mismatches**, in the same numbers of cases as the Mac
  reports give. (`xchacha` and `pqid` were proved before.)
- **linux-arm64:** all eight static libraries build here, and have since been run
  under emulation with 0 mismatches: `linux-arm64.md`.
- **Speed** measured again, Blood against Rust.

**Open**

- Three `harness-keys` test files (`random`, `release`, `wipe`) use macOS
  calls. They pass here only with `linux-keys-harness.patch` (beside this
  file), which is not applied: see "For the owner".
- `--asan` and `--ubsan` did not run: Clang's runtime for them is not installed.
- Constant time on arm64 was only read, not checked by a tool
  (`linux-arm64.md`). x86-64 was checked: `linux-ct-primitives.md`.

**For the owner:** four points, at the end.

## Setup

Linux x86-64, a shared 4-core cloud machine (Intel Xeon 2.10 GHz, AVX2), 15
GB; Blood 0.0.22 (#22a8a91f, store vintage #97d9c993); cargo 1.100.1; glibc
2.39. Nothing was installed. The crates pinned in the harness lock files were
fetched from crates.io (`cargo fetch --locked`), as the cache was empty.

**libcrux takes another path here than on the Mac.** On x86-64 it picks its
AVX2 code at run time, for ML-KEM and ML-DSA. The Mac compared with NEON
(ML-KEM) and portable code (ML-DSA). So these runs are also Blood's first
comparison with libcrux's AVX2 code.

## 1. The ports on Linux x86-64

**Which sources.** `p256` and `p384` were built here before commit 8f5bc83 of
the same day, which added a scalar type and point equality to both. The counts
below are for the ports without it. Rerun later the same day with it (default
seed): `p256` 3,978,311 comparisons and `p384` 4,018,230, 0 mismatches; the
parts the two runs share have the same counts. Blood tests then: 30 of 30 and
28 of 28 (`--release`).

Blood tests, `blood test` and `blood test --release`: all pass.

| Package | Passed (each mode) | Mac report | `--guard`, dev and release |
|---|---|---|---|
| `keys` | 20 of 20 | 20 | not run |
| `mlkem` | 16 of 16 | 16 | 16 of 16 |
| `mldsa` | 16 of 16 | 16 | 16 of 16 |
| `frost` | 14 of 14 | 14 | 14 of 14 |
| `p256` | 25 of 25 | 25 | not run |
| `p384` | 23 of 23 | 23 | not run |

Harness against the Rust crates. "Mac" is the figure of that port's own
report, not rerun by me.

| Port | Run | Comparisons or cases here | Mismatches | Mac |
|---|---|---|---|---|
| `mlkem` | default | 1,856,000 | 0 | same |
| `mlkem` | `MLKEM_N=1000000` | 18,560,000 | 0 | same |
| `mldsa` | default | 2,466,994 comparisons: field 1,914,494; transform 8,000; key generation 150,000; signing 290,000; verification 100,000; long context 4,500 | 0 | same case counts, and the same split of the 100,000 verdicts |
| `frost` | default | 2,580,000 cases | 0 | same per test, as are the accepted and refused counts |
| `p256` | default seed | 2,879,096 | 0 | same |
| `p256` | seed 2 | 2,878,880 | 0 | same |
| `p384` | default seed | 2,918,774 | 0 | same |
| `p384` | seed 2 | 2,919,461 | 0 | same |
| `keys` | default seed | 200,000 seal, open and refuse each; 200,000 HMAC and HKDF; 216,384 hex; 50,000 stream, file key and SHA-256; 2,020 random PBKDF2 | 0 | same |
| `keys` | seed `0x1234abcd9876` | as above, without PBKDF2 | 0 | same |

Known-answer tests, all pass: `mldsa` 2, `frost` 3, `p256` 7, `p384` 6,
`keys` 5 (ML-KEM's are in its Blood tests).

More on `keys`:

- `nocompile.sh`: 14 of 14 as expected. `switch-blob.sh`: 11 lines changed, 2
  of 2 tests pass. Both equal the Mac.
- **The second reference was run too.** crypto-seam was built in a scratch
  copy from the public `vultisig/vulti` at the revision the seam pins
  (336499a). The cases compared with it: 200,000 seal, 200,000 HMAC and HKDF,
  216,384 hex, 50,000 stream, on each seed, 0 mismatches. Without that library
  the tests say SKIPPED for this part and still pass.
- With the patch: `random` 6 of 6 (1,000,000 draws, 0 repeats), `release` 1 of
  1 (15 exports, none of test mode), `wipe` 1 of 1 (nothing of a key left
  after any operation; a key released without its wipe is found, so the
  search works). So 22 of 22 tests pass, as on the Mac; 14 of those 22 pass
  without the patch.
- The wipe test's "on this thread's stack" label is wrong on Linux: it means
  "within 8 MiB of the stack pointer", and here Blood's heap is that near. No
  assertion on Blood's wipes depends on it. The control that looks for a live
  stack array does use it, so that control is weaker here.
- Random bytes: `getentropy` here is glibc's, a loop around the `getrandom`
  system call (read in the machine code), not a user-space generator. A request
  over 256 bytes is refused with errno 5, where macOS gives 22.

## 2. NIST ACVP vectors

Source: `usnistgov/ACVP-Server`, `gen-val/json-files`, commit
`3adf0837732eab0f801b387692b2db2166687208` (2026-12-21). The 14 files used
(`prompt.json` and `expectedResults.json` of seven vector sets) are 26 MB, so
they are not committed. `vectors/acvp/fetch.sh` fetches them and checks each
against `vectors/acvp/SHA256SUMS`, which holds the 14 hashes.

The runners are `harness-mlkem/tests/acvp.rs` and `harness-mldsa/tests/acvp.rs`,
over a small JSON reader in `vectors/acvp/acvp.rs`. No crate was added. They
are ignored by default, so a run without the files is unchanged, and they
assert how many cases ran.

### ML-KEM-768: nothing left out

| Vector set | Group | What | Cases | Blood | libcrux (AVX2) | libcrux portable |
|---|---|---|---|---|---|---|
| keyGen-FIPS203 | 2 | key generation | 25 | 25 | 25 | 25 |
| encapDecap-FIPS203 | 2 | encapsulation | 25 | 25 | 25 | 25 |
| | 5 | decapsulation | 10 | 10 | 10 | 10 |
| | 9 | decapsulation key check | 10 | 10 | 10 | one check for both |
| | 10 | encapsulation key check | 10 | 10 | 10 | 10 |
| encapDecap-FIPS203-tr1 | 3 | decapsulation, key from its seed | 15 | 15 | 15 | 15 |
| | 4 | decapsulation, expanded key | 27 | 27 | 27 | 27 |
| | 8 | encapsulation | 25 | 25 | 25 | 25 |
| | 11 | encapsulation key check | 10 | 10 | 10 | 10 |
| | 14 | decapsulation key check | 10 | 10 | 10 | one check for both |
| **Total** | | | **167** | **167** | **167** | **147 of 147** |

Comparisons: Blood 294 (its two decapsulation entry points are both checked),
libcrux 242, portable 222.

### ML-DSA-65

| Vector set | Groups | What | Cases | Blood | libcrux |
|---|---|---|---|---|---|
| keyGen-FIPS204 | 2 | key generation | 25 | 25 | 25 |
| sigGen-FIPS204 | 3, 15 | external, pure (deterministic, hedged) | 30 | 30 | 30 |
| | 10, 22 | internal, message | 30 | 30 | 30 |
| sigGen-FIPS204-tr1 | 5, 7, 29, 31 | external, pure (seed and expanded key) | 60 | 60 | 60 |
| | 18, 20, 42, 44 | internal, message | 60 | 60 | 60 |
| sigVer-FIPS204 | 3 | external, pure | 15 | 15 | 15 |
| | 10 | internal, message | 15 | 15 | 15 |
| **Total** | | | **235** | **235** | **235** |

260 comparisons a side. Every group has 15 cases but key generation. In all 30
verifications both sides also give the same reason (6 accepted). The run was
repeated with libcrux built without AVX2: 235 of 235 again.

Not run, 210 cases:

| Groups | Cases | Why |
|---|---|---|
| Pre-hash (HashML-DSA): sigGen 4, 16; tr1 6, 8, 30, 32; sigVer 4 | 105 | not in the port and not used by Vulti's core |
| External mu: sigGen 9, 21; tr1 17, 19, 41, 43; sigVer 9 | 105 | neither side has an entry point that takes mu |

libcrux does offer one pre-hash form, SHAKE-128. The 9 of those 105 cases that
use it pass on libcrux alone.

The other parameter sets (ML-KEM-512 and -1024, ML-DSA-44 and -87) are not what
the ports are built for. As an extra, scratch builds of the ML-DSA port with
only its constants changed were run: ML-DSA-44 and ML-DSA-87 each pass 235 of
235 on both sides.

### Can the ACVP tests fail?

Altered vectors (one expected answer changed in each group): Blood and libcrux
each fail exactly the altered cases, 10 for ML-KEM and 15 for ML-DSA.

Broken copies of the ports (scratch only):

| Broken copy | NIST's vectors | Our differential test |
|---|---|---|
| ML-KEM: rounding 1665 for 1664 | caught, 14 of 167 fail | not rerun here |
| ML-KEM: rejection secret copied one byte short | caught, 36 fail | not rerun here |
| ML-KEM: decapsulation key check always accepts | caught, 10 fail | not rerun here |
| ML-KEM: key check lets the coefficient q through | **not caught** | caught, 3,754 of 46,254 key-check comparisons |
| ML-DSA: Decompose multiplier 1024 for 1025 | caught, 186 of 235 fail | not rerun here |
| ML-DSA: commitment hash not compared | caught, 18 fail | not rerun here |
| ML-DSA: repeated hint index accepted | **not caught** | caught, 374 of 10,000 verifications |
| ML-DSA: verifier's z bound off by one | **not caught** | caught, 94 of 10,000 verifications |
| ML-DSA: signer's low-bits bound off by one | **not caught** | caught, 36 of 29,000 signing comparisons |

The three ML-DSA rows were run at a tenth of the counts; the Mac report has the
same 374, 94 and 36.

So NIST's vectors confirm the formats and the main path against an outside
source. They do not replace the differential tests, which hit the boundaries.

## 3. linux-arm64

**Superseded by `linux-arm64.md`,** which ran them later the same day. This was
the state before anything was downloaded:

| Step | Result |
|---|---|
| Static library, `--target aarch64-unknown-linux-gnu` | built for all eight: xchacha, keys, mlkem, mldsa, frost, p256, p384, pqid. The objects of mlkem and p256 were checked to be AArch64 ELF |
| Static library, `aarch64-unknown-linux-musl` | built (tried for xchacha) |
| Static library, `aarch64-linux-android` | refused: "supported for arm64 Apple and Linux ELF targets only" |
| Shared library | fails for all eight: no arm64 C library or start files here (`cannot open crti.o`, `unable to find library -lc`) |
| Harness for arm64 | not built: Rust's arm64 target is not installed |
| Running anything | **not run**: the processor is x86-64 and there is no emulator |

That a library builds says nothing about whether it is right. The runs,
and a reading of the machine code: `linux-arm64.md`.

## 4. Speed

Shared 4-core cloud machine, x86-64, release builds, nothing else of mine
running (load about 1). Three full rounds of each harness's own benchmark.
Times are the median of the three rounds' medians; ratios are the lowest and
highest seen. Absolute times moved by up to a factor of two between rounds, so
trust the ratios more, and small differences not at all. A ratio below 1 means
Blood is faster.

| Operation | Blood | Rust | Blood / Rust | Mac report's ratio |
|---|---|---|---|---|
| XChaCha20-Poly1305 seal, 64 B | 247 ns | 1,411 ns | 0.16–0.18 | 1.05 |
| seal, 1 KiB | 661 ns | 2,336 ns | 0.28–0.33 | 0.41 |
| seal, 1 MiB | 501 µs | 944 µs | 0.53–0.58 | 0.26 |
| HMAC-SHA256, 64 B | 339 ns | 280 ns | 1.21–1.27 | 1.48 |
| PBKDF2, 2^20 | 114.5 ms | 113.4 ms | 0.97–1.03 | 1.12 |
| ML-KEM key generation (AVX2) | 25.0 µs | 24.6 µs | 1.02–1.12 | 1.25 (NEON) |
| ML-KEM encapsulation (AVX2) | 27.7 µs | 19.4 µs | 1.43–1.45 | 1.33 (NEON) |
| ML-KEM decapsulation, unchecked (AVX2) | 33.5 µs | 20.2 µs | 1.54–1.66 | 1.51 (NEON) |
| ML-KEM key generation + decapsulation (AVX2) | 56.2 µs | 48.7 µs | 1.15–1.46 | 1.36 (NEON) |
| the same, libcrux portable | 56.2 µs | 82.0 µs | 0.68–0.79 | 0.79 |
| ML-DSA key generation (AVX2) | 101 µs | 77 µs | 1.32–1.58 | |
| ML-DSA sign (AVX2) | 338 µs | 189 µs | 1.79–2.14 | |
| ML-DSA verify (AVX2) | 80 µs | 76 µs | 1.06–1.32 | |
| ML-DSA key generation (libcrux portable) | 95 µs | 126 µs | 0.75–0.76 | 1.45 |
| ML-DSA sign (portable) | 327 µs | 393 µs | 0.83–0.84 | 1.24 |
| ML-DSA verify (portable) | 77 µs | 117 µs | 0.65–0.66 | 1.48 |
| Ed25519 verify | 112 µs | 42 µs | 2.5–3.4 | 3.0 |
| Ed25519 s × B | 79 µs | 12.8 µs | 6.0–7.4 | 7.0 |
| FROST two-signer signature | 2.34 ms | 1.66 ms | 1.4–1.5 | 1.3 |
| P-256 ECDH | 120 µs | 126 µs | 0.95–0.98 | 0.77 |
| P-256 sign (DER) | 155 µs | 85 µs | 1.77–1.90 | 1.45 |
| P-256 verify (DER) | 236 µs | 136 µs | 1.73–1.80 | 1.39 |
| P-256 hash-to-curve | 53.9 µs | 25.6 µs | 1.82–2.15 | 1.14 |
| P-384 ECDH | 337 µs | 440 µs | 0.77–0.84 | 0.69 |
| P-384 sign (DER) | 456 µs | 278 µs | 1.58–1.64 | 1.79 |
| P-384 verify (DER) | 823 µs | 600 µs | 1.31–1.48 | 1.65 |

In words: Blood is ahead on XChaCha20-Poly1305 at every size and on P-384 ECDH,
about level on PBKDF2, P-256 ECDH and ML-KEM key generation, and behind on the
rest, most of all on Ed25519 base-point multiplication. Against libcrux's
portable code Blood is faster; against its AVX2 code it is slower. The P-256
and P-384 timing-spread tables show no pattern by secret: medians within 1.4%
of random, fastest batches up to 8% apart in noisy rounds. That is weak evidence.

## Changes made, each its own commit

- `harness-mlkem/src/bin/bench.rs`: three benchmark rows that name NEON are
  compiled on arm64 only. Without it no test of that harness built on x86-64.
  The Mac's build is unchanged by construction; it was not rebuilt there.
- The ACVP script, reader and two test files.

## For the owner

1. **Apply `reports/crypto/linux-keys-harness.patch`?** My instructions allowed
   portability changes to scripts and none to harness logic. This one adds a
   Linux way to list memory regions to the wipe test (about 20 lines) and the
   Linux names of a few C symbols, and moves the Mac's region loop into a
   function of its own. `git apply --check` passes; it was not run on a Mac.
2. **NIST's vectors miss four of the nine bugs planted here.** Keep the
   differential tests whatever ACVP says.
3. **On Linux Blood's runtime opens files.** The release library of `keys`
   imports `open` and `read`, for `/proc/self/maps`, `/proc/self/exe` and
   `/proc/self/environ` (crash reports and settings). No random source is
   among them; the library's only one is `getentropy`. The Mac's test forbids
   both imports, so the claim there does not carry over word for word. It also
   means environment variables can set options of the runtime inside a host.
4. **Constant time on x86-64** has since been looked at, with one new finding:
   `linux-ct-primitives.md`.

## How to rerun

```sh
export PATH="$HOME/.blood/bin:$PATH" BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1
R=$PWD                                   # the root of vulti-blood
for p in keys mlkem mldsa frost p256 p384; do
  (cd harness-$p && cargo fetch --locked) # first time only
  harness-$p/build-blood.sh
  (cd blood/$p && blood test && blood test --release)
done
harness-keys/nocompile.sh; harness-keys/switch-blob.sh
t() { p=$1; shift; (cd harness-$p && CARGO_TARGET_DIR=$R/target/m-$p cargo test --offline --release "$@"); }
t mlkem -- --nocapture;  MLKEM_N=1000000 t mlkem --test differential -- --nocapture
t mldsa -- --nocapture
t frost -- --nocapture --test-threads 1  # 8 minutes here
t p256 -- --nocapture;   VP_SEED=2 t p256 --test differential -- --nocapture
t p384 -- --nocapture;   VQ_SEED=2 t p384 --test differential -- --nocapture
# keys on Linux without the patch; with it, plain `t keys -- --nocapture`
t keys --test differential --test pbkdf2 --test vectors -- --nocapture
# NIST ACVP
vectors/acvp/fetch.sh
t mlkem --test acvp -- --ignored --nocapture
t mldsa --test acvp -- --ignored --nocapture
# libcrux without AVX2, in a target folder of its own
(cd harness-mldsa && LIBCRUX_DISABLE_SIMD256=1 CARGO_TARGET_DIR=$R/target/m-mldsa-portable \
  cargo test --offline --release --test acvp -- --ignored --nocapture)
# speed
for p in xchacha keys mlkem mldsa frost p256 p384; do
  (cd harness-$p && CARGO_TARGET_DIR=$R/target/m-$p cargo run --offline --release --bin bench); done
# linux-arm64, build only
(cd blood/p256 && blood build p256 --release --emit staticlib --target aarch64-unknown-linux-gnu -o /tmp/libp256-arm64.a)
```
