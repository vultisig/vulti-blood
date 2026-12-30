# The fork's `@scrub`, checked on passkey (experiment, 2026-12-25)

An independent check of `reports/fork/scrub.md`: branch `vulti/scrub` of
vultisig/blood at aece3d4, built here and not changed, on `blood/passkey` as at
952436e (p256 205e282, sjson 64951c1). Linux x86-64, one machine, with
AVX-512. Nothing here ships and no cryptographer has reviewed it.

*All four checks are on passkey as at 9b07136 or before. Its last code (p256
6648ead, signing in a frame that is written over) leaves nothing on the stack
without any mark; what it still leaves, in registers and after a trap, is what
`@scrub` is for: see `passkey.md`. The marks were not tried on that code.*

**Read this first. Four checks, the newest at the top. Where it stands (fourth
check, `vulti/all` at b15c6db): nothing is left by marked passkey, nor in the
mask registers by the probe. With 33 marks it costs no time that can be measured,
and all operations are under Rust's time with the built-in LLVM. A trap still
leaves key and nonce (second check; not run again).**

## Fourth check: `vulti/all` at b15c6db

The mask registers are cleared again when the body calls out, and the wipe ends
at the body's stack pointer, not below it. Built here, on the same
`blood/passkey` (9b07136).

- **The leak is closed.** `scrub/probe`: 24 of 24 rows silent, static and shared; at
  6a1067b text `==` text showed in all six lengths.
- **Leftovers:** 18 of 18 looks find nothing for few (33 marks), static with both
  back ends and shared, and for middle (62), static with the built-in LLVM. No
  register varies with the key but rax after `assert` (the answer's length).
- few, both back ends, static: both seeds, 0 mismatches in 2,862,409 comparisons
  each.

Medians of 13 runs of 7, builds in turns, load about 1.2 to 2. The machine had
restarted since the third check and is noisier; `folds` went up for stock too
(0.91 before), so compare within this table only.

| Ratio to Rust | stock | **few** | middle | clang: stock | clang: few | shared: stock | shared: few |
|---|---|---|---|---|---|---|---|
| JSON | 0.88 | **0.87** | 1.02 | 0.89 | 0.91 | 0.91 | 0.92 |
| COSE key | 0.57 | **0.57** | 0.54 | 0.56 | 0.57 | 0.54 | 0.54 |
| `register` | 0.19 | **0.20** | 0.19 | 0.19 | 0.20 | 0.18 | 0.18 |
| `assert` | 0.30 | **0.31** | 0.29 | 0.30 | 0.31 | 0.29 | 0.30 |
| `folds` | 0.99 (0.88 to 1.04) | **0.96** (0.84 to 1.02) | 1.08 | 1.06 | 1.05 | 1.05 | 1.04 |

- 33 marks: within the noise of stock everywhere. Where clang and the shared
  library are over 1.00 in `folds`, stock is as well.
- 62 marks: JSON 1.02 (the fork's estimate was 1.03), `folds` 1.08.
- sha256: stock `1fc81703`, clang `97b96a43`, shared `8ecc01bc`; few `72c2a0ee`,
  clang `8012a963`, shared `f8b46d73`; middle `1071f4a6`. Without marks the fork's
  library is the same as at fceb58a (`bab0b3e7`).
- Not run on this commit: valgrind, broken copies, other `--opt` levels, a trap.

**seal, a correction** (`scrub/mark_seal.py`, `blood/seal` 8c2c6ee, this commit, both
back ends). The third check says `random_scalar` should carry no mark of its own.
That was read from its time alone and is **wrong**: without the mark, "middle"
leaves a coefficient of the sharing polynomial whole on the stack after `deal`
and `reshare_part` (32 of 32 bytes); with one share it gives the secret of a
threshold of two. Nor is it surely faster (1.13 to 1.54 of Rust in three runs).
It keeps its mark. `vs_reshare_part` and `reshare_part` are marked now too, and
"middle" then leaves nothing in any row.

## Third check, addition: 6a1067b, and the shared library

The fork's head moved to 6a1067b. **Its static library of marked passkey (few,
built-in LLVM) is byte for byte that of fceb58a** (sha256 `8707b0b6…`), so what the
third check says of that one holds for it.

Its session asked for the shared library too (`--emit cdylib`, which is always
clang with ThinLTO; `VPK_BLOOD_KIND=dylib` for the harness). Not looked at in the
checks before.

| Operation | stock .so `8ecc01bc` | none `86b1f656` | few `45fbc39b` | middle `3a8763b4` |
|---|---|---|---|---|
| `create` | 0.02 | 0.02 | 0.02 | 0.02 |
| JSON read and written | 0.89 | 0.91 | **0.93** | **1.02** (1.01 to 1.02) |
| COSE key | 0.55 | 0.54 | 0.54 | 0.55 |
| `register` | 0.19 | 0.19 | 0.19 | 0.19 |
| `assert` | 0.30 | 0.28 | 0.30 | 0.30 |
| `folds`, 100 logins | 0.98 (0.97 to 1.05) | 0.99 | **0.99** (0.94 to 1.00) | **1.07** (1.05 to 1.08) |

- Of the 18 looks few and middle pass 18, none 11. No register varies with the
  key but rax after `assert`.
- Without marks this build leaves something else after `assert` than the static
  one does: not the key itself but the nonce, its inverse, r·d and z + r·d, each
  whole. Any of them gives the key, with the signature. Stock 0.0.22's shared
  library does the same.
- The mask registers: the same leak as below, at every length.
- few and middle: both seeds, 0 mismatches in 2,862,409 comparisons each.
- So with 33 marks passkey is at or under Rust's time as a shared library too; with
  62 JSON and `folds` are over.
- Not run on it: valgrind, the broken copies, `--opt` other than the default, a
  trap.

## Third check: `vulti/all` at fceb58a

What changed there: std's tiny helpers are inlined again; a cheaper wrapper,
which leaves k0 to k7 and the x87 registers alone; a warning that names unmarked
callees. Built here (3 min 47 s, and 1 min 44 s for std), on `blood/passkey` as
at 9b07136.

### The mask registers do hold something about a secret

The fork's reason for leaving them: "a bit for each byte compared, never the
bytes". True, and it is the trouble. `scrub/probe` has four marked functions that
get a secret and a guess; `probe.c` calls them with 200 secrets and one guess
and reads k0 to k7 and the x87 registers at the return. 16 to 256 bytes:

| Marked function | f5fd94b (cleared) | **fceb58a** | no mark, stock |
|---|---|---|---|
| **text `==` text** | nothing | **k1 says of up to 32 bytes, for each, whether the guess has it right: 200 of 200 secrets, at every length** | the same |
| bytes `==` bytes (a loop in line) | nothing | nothing | nothing |
| `std.crypto.ct_eq` | nothing | nothing | nothing |
| a copy, wiped | nothing | nothing | nothing |

- It comes from glibc's `__memcmp_evex_movbe`, to which `str` comparison goes: the
  instruction `vpcmpnequb` writes the 32 bits into k1, and nothing overwrites
  them. The guess's first and last 8 bytes were right in the test (from 32 bytes
  on); it goes the same at 16 without.
- What it is worth: whoever can choose the guess and read the registers later
  (a signal frame, a context switch's save area, a crash dump, the next code to
  run) learns every right byte at once, not only how many are right from the
  front, which is what the time of such a comparison gives. Guesses of one
  repeated character, one for each of the 95 printable ones, would spell out the
  first 32 characters. Not tried end to end.
- Such a comparison is a fault in the caller already: secrets are for `ct_eq`.
  But `@scrub` is there to clear up after what a function did, and a password or
  a key in hex is a `str`.
- **x87 and MMX: nothing found**, here or in passkey; the library has no
  instruction that writes them. Leaving them alone looks right.
- **Advice:** clear k0 to k7 again whenever the body calls out, as is done for
  zmm16 to zmm31: only libc writes them in a build for x86-64-v3. A build for
  x86-64-v4 may use them itself, for spills too (`kmovq` holds 8 bytes of
  anything); none was made.

**Passkey is not touched by it.** `notes/regs_vary.py` makes the same call with six
keys, all else the same, and names every register that is not the same each time
at the return: general, zmm0 to zmm31, k0 to k7, st0 to st7. It looks for no known
form, so a half word or a mask shows too. Five operations and three refused calls:

| | Registers that vary with the key |
|---|---|
| no marks, built-in LLVM | 7 to 14 parts of registers in seven of the eight calls, none in `create` |
| middle, few; both back ends | **none**, but rax after `assert`: the length of the answer, which the signature's DER sets |

k0 and k1 are written during a call, to the same value whatever the key.

### Left behind, and speed

The 18 looks of the second check: middle 18 of 18, few 18, both back ends; few at
`--opt s` 18. Medians of five runs of 7, load about 1.5; ratio to Rust.

| Operation | stock | none | middle (62) | **few (33)** | clang: none | clang: middle | clang: few |
|---|---|---|---|---|---|---|---|
| `create` | 0.02 | 0.02 | 0.02 | **0.02** | 0.02 | 0.02 | 0.02 |
| JSON read and written | 0.88 | 0.84 | 0.97 (0.97 to 0.98) | **0.87** (0.78 to 1.02) | 0.90 | 0.99 (0.98 to 1.26) | 0.90 |
| COSE key | 0.56 | 0.55 | 0.56 | **0.58** | 0.56 | 0.55 | 0.57 |
| `register` | 0.19 | 0.19 | 0.19 | **0.20** | 0.19 | 0.20 | 0.20 |
| `assert` | 0.30 | 0.31 | 0.31 | **0.31** | 0.31 | 0.31 | 0.31 |
| `folds`, 100 logins | 0.91 | 0.86 | 0.99 (0.95 to 1.01) | **0.87** (0.86 to 1.00) | 0.99 | **1.09** (1.04 to 1.15) | 0.99 (0.90 to 1.08) |

- The fork's estimates for JSON and `folds` with marks, 0.96 and 0.91: measured
  0.97 and 0.99 with 62 marks, 0.87 and 0.87 with 33. The helpers of the package's
  own ("hex", second check) are no longer needed.
- With both the fault of the build and the fixed cost gone, the marks cost
  `assert` and `register` nothing that can be measured.
- What clearing the masks when the body calls out would add was not measured
  here. The second check, with a dearer wrapper that cleared them, had few at 0.92
  for JSON and 0.90 for `folds` (with "hex").
- few: both seeds, both back ends, 0 mismatches in 2,862,409 comparisons each;
  valgrind: the same questions, none in a wrapper. The broken copies were not run
  again on this commit.
- The new loop wipes 64 bytes a turn from the top, so it can write up to 56 bytes
  below the lowest address the body used. Dead stack, but if that lies in the
  guard page the program would crash where the body did not. Read, not met.

### The warning

Tried by taking the mark off `sign_with` and forbidding its inlining: named,
"passkey.p256.sign_with, called by passkey.p256.sign_prehash", and it is right: the
nonce, r·d and z + r·d are then on the stack, whole. But it is one line of 29; the
complete copy gets 28 (31 with 62 marks), of which all but a few never see a
secret. A list that is never empty will not be read. A way to say "this one is
all right" (a mark for "gets no secret") would let a clean build be silent.

### seal's `deal` and `sum`

`blood/seal` at 8c2c6ee (stock library `84b2676a`, as its report has it), marked by
`scrub/mark_seal.py`: "middle" is scrub.md's list carried over to today's sources,
"few" leaves out the small functions on scalars and polynomials. Medians of three
runs, built-in LLVM; ratio to Rust.

| | stock | none | middle | few |
|---|---|---|---|---|
| inside the library: `deal`, 2 of 3 | 0.75 | 0.74 | **0.85** | **0.76** |
| `deal`, 3 of 5 | 0.75 | 0.75 | **0.81** | **0.76** |
| `sum`, 2 parts | 0.30 | 0.31 | **0.52** | **0.52** |
| `Scalar::random` | 0.78 | 0.78 | **1.48** | 0.78 |
| through the C export: `deal`, 2 of 3; 3 of 5 | 1.71; 1.20 | 1.72; 1.20 | 2.17; 1.45 | 2.14; 1.39 |
| `sum`, 2 parts | 10.2 | 9.5 | 14.5 | 14.6 |
| `seal`, `open_with_secret`, 32 bytes | 0.49, 0.50 | 0.47, 0.51 | 0.51, 0.51 | 0.50, 0.51 |

- So the fork's +26% and +74% are real (here +26% and +53% through the export),
  but they are of calls of 0.4 and 0.03 µs in Rust, whose C call alone costs
  more than that. A caller inside Blood stays under Rust's time, except
  `random_scalar` (it needs its mark all the same: see the fourth check).
- Residue (`secrets residue`): middle leaves nothing but k_me after `reshare_part`,
  whose export is not in scrub.md's list; few also 8 bytes of a coefficient after
  `deal`. So for `deal` the small functions do need their marks.
- Only speed and residue were run on these copies, not the differential.

### Which library was which

Every library of the three checks (but for the addition above), and of `passkey.md` and `pairing.md`, was built
with `--emit staticlib`, never as a cdylib, so "both back ends" are two back ends.
sha256 of the .a, first 8 digits, built-in / clang, and all pairs differ; the same
source built again gives the same hash (tried with stock passkey).

| | built-in | clang |
|---|---|---|
| passkey, stock, 9b07136 | 1fc81703 | 97b96a43 |
| passkey, stock, 952436e | 16a50af3 | a536a309 |
| pairing, stock, 9b07136 | ea7e5c9a | 4cfbeb53 |
| first check, middle, before the resync / after | 02fdf48c / 85b7ee72 | e796ba98 / e13e9a12 |
| second check: none; middle; few; few, hex | 05c8290b; ed53ab73; 21fb8bef; 2ec95155 | 4d10b70d; 63b4fcdc; d91e0fc4; cc72c1f6 |
| third check: none; middle; few | bab0b3e7; 93c7032f; 8707b0b6 | 2dce5fd7; c9529e75; 713a5e0d |

## Second check: `vulti/all` at f5fd94b

The seven fork branches merged, built here (4 min 24 s, nothing downloaded),
on `blood/passkey` as at 9b07136. Same machine, same harness; the search at the
return looks at the mask registers k0 to k7 too.

**Verdict: Rust's speed AND nothing left, both, with Blood's built-in LLVM.** All
six operations are at 0.02 to 0.92 of Rust's time and nothing is found on the
stack, on the heap or in any register looked at. It takes 33 marks and two small
helpers of the package's own ("few" with "hex" below), and a build at `--opt`
1, 2, 3 or s. With clang the same is left (nothing), and only `folds` is over,
at 1.08; stock Blood with clang has 1.02 to 1.04 there. It does not hold after a
trap.

### What is left behind

18 looks at each build: `secrets residue` for the five operations (5 keys), the
return of the same five, and the return of eight calls with a spoiled passkey
(id too long, key over the order, key of 33 bytes, a comma after the last field).
How many found nothing:

| Marks | Built-in LLVM | clang |
|---|---|---|
| none | 10 of 18 | 10 of 18 |
| middle (62) | **18** | **18** |
| **few (33)** | **18** | **18** |
| few, with "hex" | **18** | **18** |

- **The hole is closed**: zmm16 to zmm31 hold nothing after the JSON call and
  after the three refused calls that showed it. Without marks they still hold
  the key's 64 digits, so the search can see it.
- **`--opt`**, middle: 1, 2, 3 and s 18 of 18; **z 12, 0 only 7**, as before (the
  key whole after the JSON call). few at 1, 2 and s: 18 of 18; not tried at z
  and 0.
- **First call.** scrub.md found 16 digits left by the dynamic linker when a
  function of libc is looked up during the call. Not seen here. This harness is
  linked with `-z now` (Rust's default). Linked with `-z lazy`, and with every
  entry of the table put back to "not looked up" just before the call
  (`UNRESOLVED=1`), about 1 KiB more stack is used, so the lookups do happen,
  and still nothing is left in any of the 13 calls. That is this program, not a
  proof: which function is first called with a secret in the registers differs
  from host to host. `-z now` stays the right advice.
- **A trap** (`trap`, right after the nonce is used), whole copies left, all 32
  bytes each:

| | middle | middle, with `wipe_array_on_trap` on the key in `assert` and on the state of the nonce's generator |
|---|---|---|
| key: bytes on the stack | 1 | **0** |
| nonce: bytes on the stack | 1 | **0** |
| key: bytes on the heap | 1 | 1 |
| key: limbs; Montgomery form | 1; 2 | 1; 2 |
| nonce: limbs; Montgomery form | 2; 1 | 2; 1 |
| r·d; z + r·d | 1; 1 | 1; 1 |

  It clears what it is given, and no more. Not reachable with it here: arrays of
  words (it takes bytes only), the copies the compiler makes, and the passkey's
  own buffer, which the block would borrow while `assert` needs the passkey. So
  a trap still leaves the key and the nonce. What would cover it is wiping the
  whole stack the call used, and its heap, where the export catches the trap.

### Speed, and where it went

Medians of five runs of 7, load about 1. Ratio to Rust (its release profile).

| Operation | stock | none | middle (62) | few (33) | **few, hex** | clang: stock | clang: middle | clang: few | clang: few, hex |
|---|---|---|---|---|---|---|---|---|---|
| `create` | 0.02 | 0.02 | 0.03 | 0.02 | **0.02** | 0.02 | 0.03 | 0.02 | 0.02 |
| JSON read and written | 0.88 | 1.07 | 1.30 | 1.07 | **0.92** (0.91 to 0.95) | 0.87 | 1.33 | 1.08 | 0.94 |
| COSE key | 0.56 | 0.56 | 0.62 | 0.64 | **0.64** | 0.57 | 0.62 | 0.64 | 0.64 |
| `register` | 0.19 | 0.19 | 0.22 | 0.22 | **0.23** | 0.19 | 0.21 | 0.22 | 0.22 |
| `assert` | 0.31 | 0.31 | 0.34 | 0.34 | **0.35** | 0.31 | 0.34 | 0.35 | 0.34 |
| `folds`, 100 logins | 0.91 | 0.91 | 1.15 | 0.94 | **0.90** (0.87 to 1.01) | 1.02 | 1.26 | 1.00 | 1.08 (1.01 to 1.10) |

(middle was measured a quarter of an hour earlier than the others.) JSON's extra
time had two causes:

1. **The wrapper's fixed cost, on short functions.** Counted in the first
   check's build: one JSON call goes through 23 wrappers, `folds` through 704
   (500 of them the JSON reader's `own`), each 70 to 260 instructions on short
   calls. **few** leaves the small functions that read and write JSON without a
   mark and marks the exports around them and the curve code. Nothing more is
   left, since the export's wrapper clears the registers and these functions
   were not seen to leave a copy on the stack. That was measured, not shown to
   hold: search again after every change of the JSON reader.
2. **The fork's build, marks or not** (none: 1.07). `std.enc.hex_nibble` and
   `hex_digit_lower` are `@inline`. Stock 0.0.22 gives their bodies to the
   package's units (`available_externally` in the IR), so LLVM inlines them; this
   build only declares them, so each of the key's and ids' digits is a call.
   `compiler/emit/direct/leaves.blood` hands such bodies out within a budget per
   unit, and the fork's branches do not change that file: either the `dev` it was
   cut from does, or the separate store of std. Which was not looked for.
   **hex** gives the package its own two helpers (`@inline(always)`, the same
   tables): 1.07 to 0.90 without marks.

"hex" is a change to the port's copies, made in scratch copies only.

### Answers and constant time

- few, and few with hex: both seeds, both back ends, 0 mismatches in 2,862,409
  comparisons for each of the four builds; known answers 2 of 2. few: 14 of 14
  broken copies caught (built-in LLVM). middle was not run again.
- The wrapper was read again: it asks once what registers the processor has
  and keeps the answer; its branches are on that and on the two addresses.
  valgrind, few: the same questions as before, both back ends, none in a
  wrapper. few with hex, built-in LLVM: the same; the table read at a digit of
  the key is now in `put_hex`, as in stock.

### Not checked here

arm64; clang 23; `--lto`; `pick` and `identities` (marked in few, but their
unmarked readers handle a stored key and were not searched); the other fork
branches on their own; whether passwords, not keys, are left by `folds`.

    harness/passkey/scrub/build.sh $dev $F few few hex        # dev, store and cache from vulti/all
    UNRESOLVED=1 ...at_return.py                              # needs RUSTFLAGS="-C relro-level=partial -C link-arg=-z -C link-arg=lazy"

# First check: `vulti/scrub` at aece3d4

## Verdict

- **Rust's speed and nothing left: nearly, not quite.** With the marks,
  nothing of the key, the nonce or their products is found on the stack, on the
  heap or in the registers `@scrub` clears, after any of the five operations
  that touch the key, on both back ends. Those that compute on the curve take
  0.21 to 0.60 of Rust's time.
- **Two things stand in the way.**
  1. **A hole in `@scrub`: it does not clear zmm16 to zmm31.** Where the
     processor has AVX-512, glibc's `memcpy` uses them, and the whole private
     key (its 64 hex digits) is still there after the JSON call and after
     three kinds of refused call, with every mark in place.
  2. Two operations that do no arithmetic go over Rust's time with the marks:
     JSON 1.27, `folds` 1.20 to 1.25 (0.87 and 0.91 on stock Blood).
- **A trap undoes all of it**, as scrub.md says: key and nonce whole on the
  stack, the key on the heap.
- **It depends on the marks being complete**, and nothing says when one is
  missing.
- The claim of scrub.md, "passkey assert 3 to 0, about +6%", holds. On the
  code of that time (d9b91d9) 0 with the marks, `assert` 1.84 to 1.96 of Rust.

`register`'s change (the key worked out once), which had been taken back,
leaves nothing, with `@scrub` and without: the new p256 was enough, and it is
in the stock package now (`passkey.md`).

## The compiler

`blood load --stage-only .`, then `blood build --dev blood.drive.main`, with
the stock 0.0.22 as seed: 3 min 40 s. Nothing was downloaded but the branch
itself. It calls itself `blood 0.0.22 (#401ad4a6, store vintage #ce5d0f30)`.

## The marked copies

`harness/passkey/scrub/mark.py <new folder> <level>` makes them from
`blood/passkey`, which is not touched; stock Blood does not compile them, so
they are not kept in the repo.

| Level | Marked functions | |
|---|---|---|
| none | 0 | the same source through the fork's compiler |
| holders | 56 | every function that holds the key or the nonce, up to the exports, and the JSON reader's `own`, `is_hex`, `unescape` |
| **middle** | 62 | those, and `minv`, `divsteps`, `mmul`, `fq_mul`, `add_affine`, `times_16`: what scrub.md advises. `mmul` and `fq_mul` run only a few times a call here |
| all | 66 | those, and the field's `fp_mul`, `fp_sqr`, `madd`, `msub` |

## What is left behind

Two searches, for the key (bytes, hex, limbs, Montgomery form), the nonce
(bytes, limbs, Montgomery form, its inverse) and the products r·d and z + r·d
(Montgomery form; r and z are public, so either gives the key). Eight bytes in
a row count.

- `secrets residue`: after the call and a little of the harness's own code; all
  writable memory; 5 keys.
- `notes/at_return.py`: gdb stops at the very instruction the export returns to;
  stack, heap and registers, zmm16 to 31 among them; 1 key here (2 on
  the earlier code, with the same result).

Places / longest run / different bytes found. Both searches and both back ends
agree unless said.

| Call | What | No marks | holders | middle | all |
|---|---|---|---|---|---|
| `create` | anything | 0 | 0 | 0 | 0 |
| JSON | stack, heap | 0 | 0 | 0 | 0 |
| | registers 0 to 15 | key 1 / 16 / 16; hex 1 / 15 / 15 of 64 | 0 | 0 | 0 |
| | **zmm16 to 31** | hex 1 / 64 / **64 of 64** | **the same** | **the same** | **the same** |
| COSE key | stack, heap | 0 | 0 | 0 | 0 |
| | registers 0 to 15 | key 1 / 16 / 16 | 0 | 0 | 0 |
| `register` | anything | 0 | 0 | 0 | 0 |
| `assert` | key, Montgomery, stack | 1 / 32 / **32** | 0 | 0 | 0 |
| | nonce, Montgomery, stack | 1 / 32 / **32** | 0 | 0 | 0 |
| | nonce, limbs, registers 0 to 15 | 4 / 8 / **32** | 0 | 0 | 0 |
| | r·d; z + r·d; stack | 1 / 32 / **32** each | 0 | 0 | 0 |

"all" was built with the built-in LLVM only. "holders" is enough on this code;
on the code before the resync it was not (24 bytes of the nonce in `assert`, 8
of the key in `register` and the COSE key), and "middle" was. What is enough
changes with the code, so "middle" is what I would use.

## The hole: zmm16 to zmm31

The wrapper zeroes the 8 x87 registers, eight general ones (all a caller may
not rely on but the one with the answer) and ymm0 to ymm15. The library has no
instruction that touches zmm16 and up, so by its own code that is right. But it
calls libc, and glibc picks a `memcpy` for the processor: here
`__memmove_avx512_unaligned_erms`. After the JSON call zmm17 to zmm19 are not
zero. The key's hex is 64 bytes, one such register.

Control: the same binary with
`GLIBC_TUNABLES=glibc.cpu.hwcaps=-AVX512VL,-AVX512F,-AVX512BW` leaves nothing
in the JSON call nor in the refused ones.

It shows after the JSON call and refused calls. In the others a later public
copy happens to go over it: luck, not cover.

What would close it (not done; the compiler is not mine to change): at the end
of the wrapper, where the processor has AVX-512, zero zmm16 to zmm31, chosen
at run time as libc chooses. The processor's other registers of that kind
(k0 to k7) were not looked at.

## Trying to break it

**A secret through an unmarked helper.** `mark.py --drop` leaves the mark off;
`--never` also forbids inlining, as a large helper or one in another module
would have it.

| Unmarked, not inlined (middle otherwise) | `assert` leaves on the stack |
|---|---|
| `sign_with` | the nonce, r·d and z + r·d, whole (Montgomery form) |
| `sign_prehash` and `sign` | the key (Montgomery form) and the nonce (limbs), whole |
| `secret_into`, `scalar_into` | nothing: a later frame goes over theirs |
| `passkey.scalar_into` | nothing, the same |

Merely dropping the mark (`sign_with`, `scalar_into`, `mul`, `hex`,
`drbg_step`, the export; tried on the earlier code only) left nothing more: the
helper was inlined into a marked caller, or covered by a later frame. So one
forgotten mark is often hidden, and comes out when the inliner decides
otherwise. The compiler gives no warning when a marked function hands its
values to an unmarked one; that warning would be worth more than any list.

**Refused calls** (an id too long, a key over the order, a key of 33 bytes, a
comma after the last field of the JSON):

| Call | No marks | middle |
|---|---|---|
| `register`, id too long | 16 bytes of the key in registers 0 to 15; zmm16 to 31: hex, whole | zmm16 to 31: hex, whole |
| COSE key, key over the order | 8 of 24 bytes in registers 0 to 15; zmm16 to 31: hex, whole | zmm16 to 31: hex, whole |
| COSE key, 33 bytes | 15 bytes in registers 0 to 15; zmm16 to 31: hex, whole | zmm16 to 31: hex, whole |
| `assert` with either key; damaged JSON | nothing | nothing |

So an early return is wiped like any other; only the hole is left. (`assert`
does not look at the id's length, as in Rust, and answers.) For the key over
the order only its last 24 bytes were looked for.

**A trap** (`mark.py ... trap`: an index out of bounds right after the nonce is
used). The host gets the refusal, and the memory holds, marks or not: the key
on the heap (the passkey's own buffer, never freed nor wiped) and on the stack
as bytes, limbs and Montgomery form; the nonce in all three forms; both
products. All whole. Without marks the nonce is in registers too. `defer` does
not run either, so this is no worse than stock Blood; but a host that goes on
after a trap keeps the key in memory. No input is known that makes this port
trap; the trap was put in by hand.

**Optimisation levels** (middle, built-in LLVM):

| `--opt` | Left, other than the hole |
|---|---|
| 1, 2, 3 (3 is what `--release` gives: the same binary) | nothing |
| s | nothing (the hole did not show either). On the earlier code 8 bytes of the key after the COSE key and 8 of the nonce after `assert` |
| **z** | the key's bytes, whole, on the stack after JSON; up to whole after refused calls. On the earlier code also the nonce's inverse, whole, after `assert` |
| **0** | the key's bytes and hex, whole, after JSON and refused calls; 18 bytes after the COSE key and `register` |

At 0 and z less is inlined, so unmarked functions (the standard library's hex
reader and copies among them, which cannot be marked: the seed compiler does
not know the word) have frames of their own (not traced one by one). **Build marked code at 1, 2 or 3, and measure
again for any other.**

## Does it still answer the same

- Differential, all tests at full counts, "middle", both seeds, both back ends:
  0 mismatches in 2,862,409 comparisons each, the same counts as stock.
- Known answers 2 of 2, among them the core's own fixture.
- Broken copies made from the "middle" copy, built with the fork (built-in
  LLVM): 14 of 14 caught, with the same numbers as stock.
- Blood's own tests in the marked copy: 22 of 22.

## Constant time

- **The wrappers were read** (objdump, both back ends): 51 of them, all alike.
  One call, the body; a loop that zeroes from the lowest address the body used
  up to the stack pointer; the registers. Their two conditional jumps compare
  those two addresses. The length depends on how deep the body's own frame is,
  which is fixed when it is compiled.
- **valgrind, the key undefined**, both back ends the same: the questions of the
  stock build (key below n, key zero, nonce usable, r or s zero, the product
  at infinity; the hex table in the writer), now in the bodies, plus the
  refusal asked again by the caller, since the helpers are no longer inlined:
  `assert` 5 jumps (stock 4; 5 with clang), COSE key and `register` 3 (3),
  `create` 2 jumps and an address (2 and 2), JSON one address (2). None is in a
  wrapper.
- memcheck reports the loop's writes as invalid: they are below the stack
  pointer, past the 128 bytes the ABI keeps. It is dead stack, and a signal
  handler that runs in between is done before the loop goes on, so it does no
  harm; tools need to know (`notes/after_parse.py` steps over them).

## Speed against Rust

Built with Vulti's release profile (opt-level 3, LTO). Load about 1, the
bench itself; medians of five runs of 7. Ratio Blood / Rust; the clock wanders,
so times are not given.

| Operation | stock 0.0.22 | fork, no marks | holders | **middle** | all | clang: no marks | clang: **middle** |
|---|---|---|---|---|---|---|---|
| `create` | 0.02 | 0.02 | 0.03 | 0.02 | 0.03 | 0.02 | 0.02 |
| JSON read and written | 0.87 | 1.03 | 1.27 | **1.26** | 1.27 | 1.08 | **1.29** |
| COSE key | 0.56 | 0.57 | 0.56 | 0.59 | 0.90 | 0.56 | 0.60 |
| `register` | 0.19 | 0.19 | 0.19 | 0.21 | 0.34 | 0.19 | 0.21 |
| `assert` | 0.30 | 0.31 | 0.31 | 0.33 | 0.51 | 0.30 | 0.33 |
| `folds`, 100 logins | 0.91 | 0.90 | 1.20 | **1.25** | 1.11 | 1.02 | **1.26** |

- The marks (middle) cost `assert` 6 to 10%, the COSE key 4 to 7%, JSON about
  20%, `folds` 25 to 40%. `folds` spreads widely between runs (1.12 to 1.29).
- JSON pays before any mark: 0.87 to 1.03 with the fork's compiler alone. The
  branch is cut from a later `dev` than 0.0.22; which change does it was not
  looked for.
- `folds` reads entries, not keys: it pays because the JSON reader's `own` is
  one function for every text. A second `own` for secret texts would take most
  of that away; not tried.

## Not checked

arm64; processors without AVX-512 but by the switch above; clang 23; `--lto`;
`pick` and `identities`, which read a stored key too; swapped-out pages; signal
frames; Rust at the very return; refused calls under "all"; the tests of the
fork itself.

## Rerun

    F=<work folder>; dev=<blood-dev built from vulti/scrub>
    export BLOOD_CACHE_DIR=$F/cache BLOOD_STD_STORE=<as reports/fork/read-optimized-code.md says>
    harness/passkey/scrub/build.sh $dev $F middle middle      # or none, holders, all; BLOOD_RELEASE_CC=clang; SCRUB_OPT=z
    $F/middle.secrets residue
    $F/middle.secrets needles json 1 $F/n $F/g                # or: json 1 id|high|long|tail
    NEEDLES=$F/n GIVEN=$F/g OP=json gdb -batch -x harness/passkey/notes/at_return.py $F/middle.secrets
    $F/middle.bench
    BLOOD_DEV=$dev BROKEN_FROM=$F/middle harness/passkey/broken-copies.sh <empty folder>
