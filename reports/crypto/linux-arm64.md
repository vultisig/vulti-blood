# linux-arm64: what the cloud machine can and cannot do

EXPERIMENT, 2026-12-25. Nothing here ships and no cryptographer has reviewed
any of it. Nothing was downloaded or installed, and no port was changed.

## Answer

- **The ports build for Linux arm64. None has been run there.** This machine
  is x86-64 and has no emulator, so the "RUN" half of item D is still open for
  arm64. No Blood test, differential test or taint check has run on it.
- **The arm64 machine code was read instead** (seven ports, two compiler back
  ends). There is no division, and in what was read no branch or table index
  on a secret beyond the accept/refuse answers already accepted on x86-64.
  This is reading by eye, weaker than the valgrind check on x86-64.
- **To run it, something must be downloaded, or a native arm64 Linux machine
  used.** The list is below. Even with it, Blood's own tests stay out of
  reach by emulation unless Blood's arm64 toolchain is fetched as well.

## What is on the machine

x86-64, Ubuntu 24.04, Linux 6.18.44, Blood 0.0.22 (`#22a8a91f`), Clang 18.1.3,
Rust 1.100.1.

| Needed | Here? |
|---|---|
| Blood emits arm64 Linux objects | yes: `--emit staticlib --target aarch64-unknown-linux-gnu`, built-in LLVM and `BLOOD_RELEASE_CC=clang`, all seven ports |
| Blood emits an arm64 shared library or program | no: the link fails, no arm64 C library, `libgcc_s` or start files |
| `blood test` for another target | no: it has no `--target` |
| Compiler and linker for arm64 | yes: Clang, `ld.lld` and `llvm-objdump` support it |
| arm64 C library, headers, start files (sysroot) | no |
| `aarch64-linux-gnu-gcc`, its `ld` and `objdump` | no |
| Rust's arm64 standard library | no: only x86-64 is installed |
| The harness's crates for arm64 | yes: `cargo fetch --offline --locked --target aarch64-unknown-linux-gnu` succeeds for all seven |
| `qemu-aarch64`, `qemu-system-aarch64`, a `binfmt` entry | no |
| `/dev/kvm`, unicorn, box64, podman | no |
| Docker | the client only; no daemon answers. It would need qemu for arm64 anyway |

## What would have to be downloaded

**A. Emulation, for the differential tests** (Rust and Blood in one arm64
program, under `qemu-aarch64`). Package sizes in bytes, from the package index
already on the machine.

From `archive.ubuntu.com`:

| Package | Bytes |
|---|---:|
| `qemu-user` 8.2.2 (universe) | 9,651,934 |
| `libc6-arm64-cross` | 1,197,434 |
| `libc6-dev-arm64-cross` | 1,628,660 |
| `linux-libc-dev-arm64-cross` | 1,374,680 |
| `libgcc-s1-arm64-cross` | 61,852 |
| `libgcc-13-dev-arm64-cross` | 2,615,644 |

These six are 16.5 MB, with the Clang and `lld` already here as compiler and
linker. `libgcc-13-dev-arm64-cross` also pulls in small runtime packages
(`libgomp1`, `libitm1`, `libatomic1`, `libasan8`, `liblsan0`, `libtsan2`,
`libubsan1`, `libhwasan0`, `libstdc++6`, `gcc-13-cross-base`,
`gcc-14-cross-base`, all `-arm64-cross`): 2.7 MB more at most. If Clang does
not serve as the linker, `gcc-aarch64-linux-gnu` with everything it needs
brings the total to about 55 MB (largest: `gcc-13-aarch64-linux-gnu`
21,069,540, `cpp-13-aarch64-linux-gnu` 10,753,110,
`binutils-aarch64-linux-gnu` 3,711,922). That the small set is enough is
expected, not tried.

From `static.rust-lang.org`:

- `dist/2026-11-27/rust-std-1.100.1-aarch64-unknown-linux-gnu.tar.xz`, SHA-256
  `0d3133492cb063e54073458f05dc59d7ec05a944f6942f47854b6aef74b6ec26` in the
  manifest already here. The manifest gives no size.

**B. Blood's own tests on arm64** need Blood's arm64 Linux toolchain as well,
run under the same emulator. Whether one is published for 0.0.22, where, and
how large it is cannot be told from this machine.

**C. Or a native arm64 Linux machine** with Blood and Rust. It is the only one
of the three that also gives speeds, and valgrind for arm64. Recommended: it
closes tests, differentials, taint and speed together. Speed under emulation
means nothing.

## The machine code, read

Both back ends, built from 227a213, listed with
`harness-ct/tools/static_arm64.py`. "Branches" are conditional ones. The table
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

## What this does not show

- That any port gives the right answer on arm64.
- That nothing was missed: here nothing marks which branches depend on a
  secret, as valgrind does on x86-64. `check.sh` has no arm64 counterpart.
- What is left on the stack, which has to be measured in a running program.
- Anything about multiplications whose time depends on the operands (`DIT` is
  not set; `linux-ct-primitives.md` asks the owner about it).

## To repeat

    blood build blood/<port> --release --emit staticlib \
        --target aarch64-unknown-linux-gnu -o lib.a
    python3 -I harness-ct/tools/static_arm64.py <port> lib.a
    python3 -I harness-ct/tools/static_arm64.py <port> lib.a --show <function>
