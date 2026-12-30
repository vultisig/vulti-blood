# linux-arm64: run under emulation

EXPERIMENT, 2026-12-25. Nothing here ships and no cryptographer has reviewed
any of it. No port and no Rust was changed for this. Downloads: the owner's
decision 15.

## Answer

- **The seven primitives give the Rust's answers on arm64 Linux, under
  emulation, on both back ends: 0 mismatches.** All their vectors pass,
  NIST's ACVP included.
- **So do the 16 ports above them that could be built here,** at a twentieth of
  their usual counts and on the built-in back end only: 0 mismatches.
- **35 of 36 broken copies of the primitives are caught.** The 36th,
  `frost-second-carry`, passes the differential on x86-64 too; there Blood's
  own tests catch it, and those cannot run here.
- **Two mistakes of mine are written down below.** Runs were spoiled by my
  setup, one of them so that it passed; all were discarded and done again.
- **Not shown:** speed, constant time by measurement, anything on a real arm64
  processor. The arm64 code was read, not checked by a tool.

## How it ran

The Blood port and the Rust are linked into one arm64 program, which
`qemu-aarch64` 8.2.2 runs on this x86-64 machine. Blood 0.0.22, `blood build
--release --emit staticlib --target aarch64-unknown-linux-gnu`: static archives
from the built-in LLVM ("own") and from Clang 18.1.3 (`BLOOD_RELEASE_CC=clang`).
Rust 1.100.1. No speed was taken: under emulation it means nothing.

Downloaded, 45 MB, each checked against its published SHA-256, unpacked in a
scratch folder, nothing installed:

| From | What | Bytes |
|---|---|---:|
| archive.ubuntu.com | `qemu-user` 1:8.2.2+ds-0ubuntu1.20 | 9,651,934 |
| | `libc6-arm64-cross` 2.39-0ubuntu8cross1 | 1,197,434 |
| | `libc6-dev-arm64-cross`, the same version | 1,628,660 |
| | `linux-libc-dev-arm64-cross` 6.8.0-25.25cross1 | 1,374,680 |
| static.rust-lang.org | `rust-std-1.100.1-aarch64-unknown-linux-gnu.tar.xz`, SHA-256 `0d313349...74b6ec26` | 31,528,640 |

**The unwinder is a stub.** GCC's `libgcc_s` was not among the permitted
downloads, so `harness/ct/arm64/unwind.c` stands in for it and cannot unwind. A
Rust panic prints its message and ends the program. A failing test still
fails, but a test that expects a panic and catches it cannot run, and the tests
after a failure in the same program do not run either.

## The primitives

Sources as frozen (p256 and frost 6648ead, p384 bcce485). "Tests" are the
harness's test functions, vectors included. Mismatches: 0 in every row.

| Port | Comparisons, own | Comparisons, clang | Tests, each | Library own / clang (SHA-256) |
|---|---:|---:|---:|---|
| xchacha | 1,000,000 | 1,000,000 | 6 | `dc10a3290780099c` / `aee34909d7d951d3` |
| mlkem | 1,856,000 | 1,856,000 | 8 | `1f520391c0a3480c` / `30ce32ec8326a2ee` |
| mldsa | 2,466,994 | 2,466,994 | 11 | `bed204e3751404af` / `e0ffa92557f970ed` |
| frost | 2,580,000 | 2,580,000 | 11 | `21f6ba7b6e90d230` / `9a5e739c8341809c` |
| p256 | 3,978,311 | 397,891 (a tenth) | 17 | `ebbcb8b7400fd91c` / `8c101e5f736592c3` |
| p384 | 4,018,230 | 401,853 (a tenth) | 16 | `27489308e78d5a72` / `09e6392229a16c59` |
| keys | below | below, a tenth | 14 | `1a12947c442a3b5f` / `e0f7e3d9a4c08007` |

`keys` counts cases, and compares with vulti's own `crypto-seam` as well as with
the crates. Own back end: hex 216,384; HMAC and HKDF 200,000; seal, open and
refuse 200,000 each; stream, file key and SHA-256 50,000; PBKDF2 2,000 at random
counts and 20 at 2^20. Clang: 36,384; 20,000; 20,000; 5,000; the same 2,000 and
20.

**Vectors, both back ends, both sides:**

- NIST ACVP: ML-KEM-768 167 of 167 cases, ML-DSA-65 235 of 235 (210 do not
  apply, as on x86-64).
- P-256: Wycheproof 386, FIPS 186-4 SigGen 15, RFC 6979 2 and 1 of a longer
  digest, RFC 9380 5 and 20.
- P-384: Wycheproof 407, SigGen 15, RFC 6979 2 and 1 of a shorter digest.
- FROST: RFC 9591 and RFC 8032. XChaCha: the draft's. `keys`: HMAC, HKDF, the
  draft's box, PBKDF2 (5).

**Broken copies,** own back end, at small counts: caught 8 of 9 for frost, 6 of
6 keys, 5 of 5 mldsa, 2 of 2 mlkem, 6 of 6 p256, 4 of 4 p384, 4 of 4 xchacha.
`mldsa-low-bits` was caught by a single mismatch at these counts.

## The ports above them

Own back end, a twentieth of the counts in their tests (`siterules`: 15,000
cases a test). Sources of main at b07c2d15; mismatches 0 in every row.

| Port | Comparisons | Tests passed | Library (SHA-256) |
|---|---:|---:|---|
| shares | 413,943 + 15,000 | 28 + 4 | `844c9f2e956033d2` |
| seal | 731,908 | 16 | `0a32bc3018beb3f1` |
| seal3 | 39,693 | 9 | `49207886d145ed0e` |
| vault3 | 38,166 | 6 | `74dbfd62b25d4145` |
| cosign | 56,737 | 5 | `7277ce7d16a20bd3` |
| unlock | 57,075 | 12 | `c702c80d953e8c45` |
| vault | 154,182 | 15 | `8bdfcbb57e9ce8bb` |
| sync | 157,631 | 12 | `2f69f4ea85a8ab93` |
| actlog | 142,474 | 16 | `705a406f50c7f6ce` |
| emergency | 4,758,982 | 9 | `d2b4fc471b244c7f` |
| pairing | 150,321 | 10 | `8a6f917f196aa80e` |
| passkey | 71,541 | 10 | `cc98b09579ec5b9e` |
| sshroot | 3,500,030 | 11 | `39c9735c1a817f9f` |
| pqid | 46,489 | 8 | `fea6a1f3e66b9567` |
| quick | 5,865,352 | 12 | `8d7baaad520d950d` |
| siterules | 35,674,164 | 4 | `045fc8fa6eb8933f` |

- **`shares`, one test could not run:** `numbers_and_fills` makes Rust's random
  source panic and catches it, which the stub cannot do. The other four tests of
  that program were run one by one: 3 times 5,000 comparisons, and the system
  generator's test.
- **`quick`, one test could not run:** `what_is_left` (what stays in memory)
  starts a second copy of itself, and the kernel here cannot start an arm64
  program.
- `sshroot`'s `stackscan` program uses x86 instructions and was left out.
- `pqid`, `quick` and `siterules` ran from d3af9a4b; those sources have not
  changed since.

## What went wrong on the way

1. **The first `keys` run was discarded.** Its harness loads the `crypto-seam`
   library while running, and that was the x86-64 one. The harness died on
   loading it whatever the code did, so the sound port failed and the six broken
   copies looked "caught". The library was built for arm64 and everything
   run again; the counts above are from that run. Each of the six now fails on a
   comparison or a vector.
2. **Broken copies got into runs of sound ports.** I built the broken copies in
   the same target folders while long runs were going, and `cargo test` starts
   its test programs one after another. The `vectors` program that the full p256
   and p384 runs (own) started last was by then a broken copy's: they failed,
   with a wrong RFC 9380 point and with r = n accepted.
   - Shown to be the cause: `p256-sswu-sign` and `p384-sig-range`, run alone,
     give those same failures; the sound libraries, each in a folder of its
     own, pass.
   - **The clang runs of frost and mldsa had the same flaw and passed,** so
     their vectors proved nothing. Run again in folders of their own: 11 of 11
     each, with 129,008 and 493,456 further comparisons, 0 mismatches. The
     vectors of p256 and p384 (both back ends) and of frost and mldsa (own)
     were repeated the same way.
   - The large differentials stand. Each had started before the first broken
     copy of its port was built (the closest by about 7 minutes), and a
     running program is not changed by building a new one.

## What stays in memory, measured on arm64

`harness/ct`'s stack search ran under emulation, own and clang, with its controls
passing. The two back ends agree.

- **P-256:** nothing after signing, ECDH, k G or k P.
- **P-384:** signing leaves nothing of the key, nonce, r d, z + r d or 1/k. k P
  and ECDH leave 8 bytes of the key's limbs, and ECDH the whole shared secret;
  the Rust leaves neither.
- **FROST signing:** nothing of the products. The nonces and share found there
  are put there by the test's own entry point.
- **ML-DSA:** nothing. **ML-KEM:** as on x86-64, and less than the Rust: z twice,
  s once, the shared secret once or twice.
- Scalar types leave whole copies, as on x86-64.
- **Processor registers at return were not measured on arm64.** On x86-64 that is
  where the last pieces of a P-256 nonce were found.

## The machine code, read

Both back ends, built from 227a213, before the last changes to P-256, P-384,
FROST and ML-DSA (read again below), listed with
`harness/ct/tools/static_arm64.py`. "Branches" are conditional ones. The table
counts each port's own functions; Blood's `std` is separate, below.

| Port | Functions | Branches, built-in LLVM / clang | Divisions |
|---|---:|---:|---:|
| p256 | 53 | 274 / 301 | 0 |
| p384 | 49 | 269 / 283 | 0 |
| mlkem | 27 | 110 / 129 | 0 |
| mldsa | 35 | 325 / 368 | 0 |
| frost | 57 | 368 / 401 | 0 |
| keys | 21 | 253 / 292 | 0 |
| xchacha | 4 | 30 / 50 | 0 |

Not every function in the table was read. Read: the arithmetic, scalar
multiplication, inversion, nonce generation, signing, ML-KEM's and ML-DSA's
polynomial, sampling, packing, key-generation, decapsulation and signing code,
all of `xchacha`, and in `keys` `from_hex`, `put_hex`, `KeyRef.open`, `expand`
and three of the test entry points. **Not read:** verification, DER and point
decoding (public data), the other test entry points, among them the other 12
of `keys`, which carry a key to `std.crypto`, and FROST's `tweak`. What decides the
branches read:

- **No branch at all:** the field and scalar arithmetic of `p256`, `p384` and
  FROST's Ed25519, point addition and doubling, comparison and selection.
- **Loop counts, lengths, encoding widths, the digit's place** (never its
  value): scalar multiplication, inversion, NTTs, sampling of noise, packing,
  Keccak, SHA-2, Poly1305. Table reads scan the whole table, as on x86-64.
- **Blood's runtime:** flag bits in thread-local storage around wipes and
  traps, and the cached answer to "does this processor have SHA instructions".
- **Accept or refuse,** the same kinds as accepted on x86-64: key zero or out
  of range, nonce candidate usable, `r` or `s` zero, tag right, FROST share
  not a scalar, is a key's text hex, ML-DSA's rejected signing attempts and
  rejected key-generation samples.

The two branches the optimiser made on x86-64, since fixed with `black_box` (on
FROST's carries and on the signs in P-256's inversion), are not here either.

`std.crypto`: no division in any routine linked into the seven libraries.
Read: `ct_eq`, `ct_eq16`, `ct_eq_fixed`, the Poly1305 feed, SHA-256 and
SHA-512 compression, Keccak-f, HMAC's key XOR, and the opening of a box. The
buffering code around them was counted, not read.

**Read again at 6648ead and bcce485,** both back ends: the new signing code of
P-256, P-384 and FROST (`sign_prehash`, `sign`, `sign_frame`, `clear_below`) and
ML-DSA's `eta_block` and `expand_s`. The branches are the same accept/refuse,
length and runtime-flag ones as on x86-64, none on a secret or on a half-byte's
value, and `clear_below` is there and is called. The entry points of `keys`
listed above as not read are still not read.

## What did not run, and what this does not show

- **Blood's own tests:** `blood test` has no `--target`.
- **Constant time:** valgrind's check needs a native machine. Reading by eye can
  miss a branch, since nothing marks which ones depend on a secret. It also says
  nothing about multiplications whose time depends on the operands (`DIT` is
  not set; `linux-ct-primitives.md` asks the owner about it).
- **Speed.**
- **A real processor:** the emulator translates the code, so a fault that shows
  only on hardware (memory ordering, a processor's own bugs) would not appear.
- **The ports above the primitives:** clang builds, full counts, broken copies.
- **Ports not tried,** because their harnesses need crates that are not on this
  machine: the agent tools, blob, code_import, csv, device, genpass, health,
  helpers, idscan, item, kit, the lists, login_page, merge, password_import, the
  picture modules, rules, share, sjson, totp, vaults and others. `sjson` and
  `totp` ran only as parts of the ports above.

A native arm64 Linux machine with Blood, Rust and valgrind would close the first
four together.

## To repeat

    # A64_ROOT: the four Ubuntu packages unpacked with dpkg-deb -x
    # SYSROOT: the installed Rust sysroot's files with the aarch64 std added
    export A64_ROOT=... A64_GLUE=... SYSROOT=... CC=$PWD/harness/ct/arm64/cc.sh
    $CC -c -O2 -fPIC harness/ct/arm64/unwind.c -o $A64_GLUE/unwind.o
    llvm-ar rcs $A64_GLUE/libgcc_s.a $A64_GLUE/unwind.o
    cp $A64_GLUE/libgcc_s.a $A64_GLUE/libgcc.a
    export CARGO_TARGET_AARCH64_UNKNOWN_LINUX_GNU_LINKER=$CC
    export CARGO_TARGET_AARCH64_UNKNOWN_LINUX_GNU_RUSTFLAGS="--sysroot=$SYSROOT"
    export CARGO_TARGET_AARCH64_UNKNOWN_LINUX_GNU_RUNNER="$A64_ROOT/usr/bin/qemu-aarch64 -L $A64_ROOT/usr/aarch64-linux-gnu"
    export CC_aarch64_unknown_linux_gnu=$CC AR_aarch64_unknown_linux_gnu=llvm-ar
    # one target folder for each library, never shared; --tests, as the doc
    # tests ignore the sysroot
    (cd blood/p256 && blood build p256 --release --emit staticlib \
        --target aarch64-unknown-linux-gnu -o $LIB/libvp_p256.a)
    (cd harness/p256 && VP_BLOOD_LIB_DIR=$LIB CARGO_TARGET_DIR=$NEW cargo test \
        --offline --locked --release --no-fail-fast \
        --target aarch64-unknown-linux-gnu --tests -- --include-ignored --nocapture)
    # the code
    python3 -I harness/ct/tools/static_arm64.py p256 $LIB/libvp_p256.a

`keys` also needs `crypto-seam` built for arm64, named in `VK_SEAM_LIB`, with
`VK_REQUIRE_SEAM=1`.
