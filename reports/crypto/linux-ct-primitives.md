# Constant time of the six primitive ports on x86-64

EXPERIMENT, 2026-12-25. Nothing here ships and no cryptographer has reviewed
any of it. No port was changed: findings are written up, not fixed.

## State

**Done**, for `keys`, `mlkem`, `mldsa`, `frost`, `p256` and `p384`, Blood
0.0.22 `--release`, Linux x86-64, in two builds: Blood's default (AVX2 and
BMI2, "v3" below) and the plain x86-64 baseline (`BLOOD_CPU=-march=x86-64`).

- **One new leak (fixed since), in the baseline build only: `keys` branches on the digits of
  a key when it writes the key as hex** (finding 1). The same source has no
  such branch in the default build or in the Mac's arm64 build.
- Otherwise no branch and no address depends on a secret, except where the Mac
  reports already accept it: "accept or refuse" answers, and the rejection
  sampling of ML-KEM and ML-DSA.
- No division in any function of the ports or in the `std.crypto` functions
  they reach. The divisions in the libraries are in the runtime's allocator, on
  sizes.
- **Secrets are left on the stack** in five of the six ports (table below).
  Rust leaves copies too. `mldsa` left none that the search looks for.

**Open:** `std.crypto`'s code was watched but not read branch by branch; no
timing was measured; Linux arm64 was not looked at.

**For the owner and a cryptographer:** five points, at the end.

**After the speed work (same day).** This page is about the code before it
(64c2b4f); its numbers are of that code. Since then:

- Finding 1 is gone: `keys` writes hex eight digits at a time and no build
  branches on them (`keys.md`, "Speed against Rust").
- The compiler undid branch-free source in three more places while the ports
  were made faster (P-256's and P-384's inversion, FROST's carries). All were
  found by the taint run and closed. `reports/fork/black-box-list.md` names
  every place that rests on hiding a value from the optimiser.
- `harness/ct/check.sh` now fails on a place nobody accepted, in four builds:
  the two of this page, each with Blood's own LLVM and with clang.
- `harness/ct/results/` holds the runs on the new code, with what is left on
  the stack counted three ways: whole copies, longest run, bytes found in all.

## Method

Harness: `harness/ct`, a crate of its own over the bindings of the ports' own
harnesses. `harness/ct/run.sh <port> <output dir> [library dir]` does all of it.

1. **Watched.** The secret inputs of each public call are marked undefined for
   valgrind's memcheck, which reports each branch on, and address made from,
   anything computed from them (`tools/taint.py`).
2. **Listed.** objdump of the linked program: every conditional branch,
   division, indexed memory access, and `bsf`/`bsr`, `pdep`/`pext`, `rep` and
   gather instruction (`tools/static_x86.py`).
3. **Joined.** callgrind says which branches ran in those calls. One that ran
   and was not reported did not depend on a marked secret in those runs. One
   that did not run is printed, for reading.

"Read" below means I read the instruction and those before it and traced what
it tests. One reader, one pass.

**The check can fail.** Five copies with one leak put in
(`tools/leaky.py`, built outside the repository), all reported:

| Copy | Reported |
|---|---|
| ML-KEM: ciphertext comparison stops at the first difference | branch in `differ` |
| ML-DSA: norm check stops at the first large coefficient | 4 branches in `norm_exceeds` |
| FROST: table entry taken by index, not by scanning | addresses in `edwards.add` and `field.mul` |
| P-256, P-384: `lt` without its fix | the range check's branch moves into its callers |

The last row needs a reader. With or without the fix valgrind reports one
branch per range check, because accepting or refusing the key is one. Read in
the P-256 code without the fix, that branch is `cmp; jbe` on **the top limb of
the key** alone, the leak `p256.md` found on arm64. So x86-64 has it as well,
and the fix is needed and works there: with it, `lt` has no branch.

## Findings

### 1. Hex encoding of a key branches on its digits (new, baseline build)

`KeyRef.put_hex` uses `digit_of`, which is written with a mask. In the baseline
build the compiler turned the mask into jumps:

```
cmp  $0xa0,%dl    ; key byte: is the high digit a letter?
jae  ...
...
cmp  $0xa,%dl     ; is the low digit a letter?
jae  ...
```

- **Where:** `vk_hex_round` (reported by valgrind, and read) and
  `vk_file_key_hex`, the export that makes a new file key (read only).
- **How much:** a vector loop without branches does most of the key and a
  byte loop does the rest. In `vk_hex_round` the byte loop did 8 of the 32
  bytes. A perfect observer learns for 16 digits whether each is a letter: at
  most 15.3 bits of a 256-bit key. For `vk_file_key_hex` it was not counted.
- **Default build:** the same loop uses `cmovae`. No branch.
- **Mac:** `keys.md` reports `csel` only. New on x86-64.
- **Rust, for scale:** the `hex` crate the core uses looks each digit up in a
  table at the digit's value (reported as addresses here), and decoding
  branches on each character.

### 2. Everything else that was reported

The same places in both builds. None is new against the Mac reports.

| Port | Function | What the branch or address is on |
|---|---|---|
| `keys` | `Key.from_hex` | was the whole text valid hex; one branch after all 32 bytes |
| | `vk_hmac_verify`, `chacha20_poly1305_open_into` | does the tag match |
| `mlkem` | `sample_ntt` (key generation) | rejection sampling from rho, which is public but computed from the secret seed |
| `mldsa` | `expand_a` (key generation) | the same |
| | `sample_eta` (key generation), 3 | keep or reject a half-byte: exception 2 of `mldsa.md` |
| | `sign_mu`, 2 | accept or retry the attempt: exception 1 |
| | `sign_mu`, 24 (12 in the baseline) | hint bits while packing the accepted signature, which is public |
| | `sample_in_ball`, 1 branch and 1 address | the challenge hash: exception 3 |
| `frost` | `sign`, `vf_key_package` | is the share below l |
| `p256`, `p384` | `ecdh`, `sign_prehash`, `mul`, `mul_base`, scalar operations | key below n; key zero |
| | `sign_prehash`, 3 | nonce candidate usable; r zero; retry |
| | `encode`, `ecdh` | is the result the identity |
| `p384` | `random_scalar` | draw below n |

ML-KEM encapsulation and decapsulation, FROST `commit`, HKDF, PBKDF2, SHA-256
and sealing: nothing reported at all.

### 3. The default build needs a 2013 or later processor

Blood's default for x86-64 is x86-64-v3. The port code uses AVX2, `mulx` and
`movbe` without asking the processor first (`cpuid` appears only in SHA-256).
On an older processor these libraries would stop with an illegal instruction.
The way out, the baseline build, is the one with finding 1.

## What was read, per port

Functions of the port and its exports; default build / baseline for the first
three counts, default build for the rest. "Ran": executed while watched.
"Skipped": in a function that was watched, but this branch did not run; I read
all of these. "Never entered": in a function no watched call reached; **not
read**, except as said.

| Port | Functions | Branches | Ran | On a secret | Skipped, read | Never entered |
|---|---|---|---|---|---|---|
| `keys` | 44 | 591 / 597 | 334 / 335 | 2 / 4 | 79 | 172: test-mode exports; `fill` and the two `release` functions, which were read |
| `mlkem` | 23 | 199 / 205 | 184 / 190 | 3 / 3 | 15 | 0 |
| `mldsa` | 25 | 249 / 234 | 224 / 209 | 31 / 19 | 23 | 2: the export for field tests |
| `frost` | 53 | 337 / 333 | 247 / 246 | 2 / 2 | 71 | 19: variable-time multiplications for verification; exports for field tests |
| `p256` | 39 | 299 / 298 | 223 / 223 | 17 / 17 | 32 | 44: DER of a signature |
| `p384` | 38 | 312 / 312 | 215 / 215 | 18 / 18 | 37 | 60: the same |

The skipped branches test lengths and buffer room, the form byte of a public
point, signer lists (public), error codes, runtime flags and whether a pointer
to free is empty. One, in the scalar test export of `frost`, is "below l or
refused". In the baseline their number is the same in every function but
`frost.ordered`, `frost.session` and `p256.sign_prehash`. There only those of
`keys.expand`, `KeyRef.open`, `xchacha.seal` and `vk_hex_round` were read
again; the rest were compared by count.

Per function, with every skipped branch printed beside its test:
`harness/ct/results/x86-64-v3/` and `results/x86-64/`. The core arithmetic
(`mmul`, `add`, `double`, `lt`, `sswu`, `field.mul`, `scalar.mont`,
`edwards.mul`, `ntt`, `inv_ntt`, `reduce`, `norm_exceeds`, `differ`) ran
completely: its few branches are loop counters.

**`std.crypto`, watched, not read.** 250 of 453 branches ran in `keys`, 99 of
387 in `mlkem`, 162 of 497 in `mldsa`, 45 of 66 in `frost`, 72 of 110 in
`p256`, 79 of 122 in `p384`; none was reported but the tag verdict. Those not
run were only sorted by what they compare: buffer positions, small constants
such as block sizes, and processor flags.

**SHA-256 takes other code here than under valgrind.** This processor has SHA
instructions; valgrind hides them. That routine (`__blood_sha256_shani`) was
read: one branch, the block counter, and no indexed access.

**Not read and not watched:** ECDSA signatures in DER form (the DER code gets
the finished, public signature); variable-time functions on public data;
lengths other than those in `src/main.rs`; refused inputs, such as a key not
below n or bad hex.

**Processor.** `mul`, `mulx` and the vector multiplies are taken to be
independent of their operands. Intel promises that on recent processors only
with the DOITM mode on. Blood does not set it, nor do the Rust crates.

## What is left on the stack

`vct residue` fills 256 KB of stack with a pattern, makes one call and searches
for its secrets. Whole copies, default build; "words" are 8-byte pieces with no
whole copy. The baseline is about the same (`results/`). The harness's wrappers
run on the same stack and return some answers by value, on both sides.

| Port | Call | Secret | Blood | Rust |
|---|---|---|---|---|
| `keys` | every call with a key | key, HKDF middle key, derived key, shared secret | 0 | 0 to 2 |
| | `pbkdf2` | the result | 1 | 1 |
| | `open` | plaintext | 1 | 1 |
| `mlkem` | key generation | z; s (packed) | 2; 1 | 3; 5 |
| | encapsulation | shared secret | 2 | 3 |
| | decapsulation | shared secret; m, r, s, z | 1; 0 | 2; up to 3 |
| `mldsa` | key generation, signing | seed, rho', rho'', K, s1 | 0 | 0 to 3 |
| `frost` | `commit` | hiding nonce; binding nonce | **3; 5** | 4; 5 |
| | `commit` | signing share; random bytes | 1; 1 | 1; 0 |
| | `sign` | hiding nonce; binding nonce; share | **2; 2; 1** | 1; 2; 2 |
| | `key_package` | moved share | 1 | 2 |
| `p256` | `ecdh` | key; shared secret (limbs) | **1**; 1 | 1; 0 |
| | `sign` | key; nonce | words; words | words; 2 |
| `p384` | `ecdh` | key; shared secret (limbs) | words; 1 | 1; words |
| | `sign` | key; nonce | words; words | 2; 3 |
| | `random_scalar` | the scalar | 1 | 1 |

- **FROST nonces matter most:** a nonce and its signature share give the
  signing share. `frost.md` found one copy left by reading; the search finds
  three and five after `commit`, some of them perhaps the wrapper's.
- `p256.md` says both stack copies of the ECDH key are cleared. In this build
  one copy, as limbs, is left; in the baseline build a single word is.
- Decision 11 (wait for the fork's `scrub`) covers these. Nothing was reshaped.

Heap and registers were not searched.

## For the owner and a cryptographer

1. **Hex encoding in the baseline build** (finding 1). A likely repair is what
   fixed `lt`: hide the mask from the optimiser. I did not try it. It also
   matters which x86-64 build is ever used.
2. **Which processors should an x86-64 build support?** The default does not
   start on old ones; the baseline compiles the same source differently, and
   worse. Any other setting needs this check again.
3. **The compiler has now undone branch-free source in two places** (`lt`, and
   `digit_of` on one target only). Nothing in the language prevents a third.
   `harness/ct/run.sh` can be rerun after each compiler or source change.
4. **FROST nonces left on the stack** after `commit` and `sign`.
5. **Is DOITM (and DIT on arm64) wanted** for the multiplications?

## How to rerun

```sh
export PATH="$HOME/.blood/bin:$PATH" BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1
for p in keys mlkem mldsa frost p256 p384; do
  harness/$p/build-blood.sh && harness/ct/run.sh $p /tmp/ct/v3; done
# the baseline, one port (keys: from target/m-keys/pkg-testmode, as libvk_keys_test.a)
mkdir -p /tmp/ct/lib && (cd blood/p256 && BLOOD_CPU=-march=x86-64 blood build p256 --release --emit staticlib -o /tmp/ct/lib/libvp_p256.a)
CARGO_TARGET_DIR=$PWD/target/m-ct-base harness/ct/run.sh p256 /tmp/ct/base /tmp/ct/lib
# copies with a leak: build, then run.sh with <dir>/<name>/lib as the library dir
python3 -I harness/ct/tools/leaky.py . /tmp/ct/leaky
```

Needs valgrind (3.22 here) and objdump. Under a minute a port once built.
