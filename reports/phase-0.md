# Phase 0 baseline

Date: 2026-12-24

What Vulti's Rust is today, before any module is ported: the numbers every
later phase is compared against (PHASES.md, "The gate").

## What was measured

- **Pin:** `e11f4134de84a6659061831409026c0c61bca185`, Vulti's `main`
  ("An unlock no longer waits for a connection that failed once (#7)",
  2026-12-24), read from the local clone `../vulti-new`.
- **Machine:** Apple M5 Max (arm64), 18 cores, 128 GB, macOS 26.6 (25G72).
- **Rust:** rustc 1.100.0 (0ef1bc386 2026-11-09), cargo 1.100.0
  (3acc79c0c 2026-11-05).
- **Blood:** not installed. Nothing here was built or run with it.

## Lines

`scripts/loc.sh`. Code is a file's lines before its `#[cfg(test)] mod`;
blank lines and comments are counted. The Blood column is 0 until a module
is ported.

### vulti-core/src by tier

| Module | Lines | Code | In-file tests | Blood |
|---|---:|---:|---:|---:|
| **Tier 1: plain logic, no crypto library** | | | | |
| `idscan` | 1308 | 1022 | 286 | 0 |
| `item` | 834 | 566 | 268 | 0 |
| `code_import` | 643 | 611 | 32 | 0 |
| `login_page` | 412 | 208 | 204 | 0 |
| `usage` | 294 | 231 | 63 | 0 |
| `merge` | 258 | 258 | 0 | 0 |
| `csv` | 234 | 106 | 128 | 0 |
| `error` | 75 | 75 | 0 | 0 |
| *Subtotal* | *4058* | *3077* | *981* | *0* |
| **Tier 1b: the picture key's signal processing** | | | | |
| `picture/hidden/gallery` | 1829 | 1829 | 0 |  |
| `picture/hidden/read` | 977 | 977 | 0 |  |
| `picture/hidden/tests` | 472 | 0 | 472 |  |
| `picture/hidden/attack` | 320 | 320 | 0 |  |
| `picture/hidden/fft` | 277 | 173 | 104 |  |
| `picture/hidden/mod` | 259 | 259 | 0 |  |
| `picture/hidden/image` | 228 | 228 | 0 |  |
| `picture/hidden/embed` | 214 | 214 | 0 |  |
| `picture/hidden/conv` | 91 | 63 | 28 |  |
| `picture/hidden/par` | 62 | 62 | 0 |  |
| `picture/mod` | 41 | 41 | 0 |  |
| *Subtotal* | *4770* | *4166* | *604* | *0* |
| **Tier 2: needs only hashes or randomness** | | | | |
| `health` | 847 | 613 | 234 | 0 |
| `totp` | 555 | 409 | 146 | 0 |
| `genpass` | 339 | 211 | 128 | 0 |
| *Subtotal* | *1741* | *1233* | *508* | *0* |
| **Tier 3: storage and protocol built on crypto calls** | | | | |
| `sync` | 1793 | 1793 | 0 | 0 |
| `quick` | 1166 | 1166 | 0 | 0 |
| `activity` | 838 | 838 | 0 | 0 |
| `passkey` | 627 | 456 | 171 | 0 |
| `ssh` | 613 | 421 | 192 | 0 |
| `backup` | 323 | 323 | 0 | 0 |
| `vaults` | 231 | 231 | 0 | 0 |
| `device` | 159 | 159 | 0 | 0 |
| `share` | 153 | 153 | 0 | 0 |
| `blob` | 130 | 130 | 0 | 0 |
| *Subtotal* | *6033* | *5670* | *363* | *0* |
| **Tier 4: the cryptography itself** | | | | |
| `vault` | 932 | 932 | 0 | 0 |
| `emergency` | 759 | 725 | 34 | 0 |
| `pairing` | 747 | 747 | 0 | 0 |
| `sharing` | 463 | 463 | 0 | 0 |
| `frost` | 325 | 325 | 0 | 0 |
| `cosign` | 287 | 287 | 0 | 0 |
| `group` | 235 | 235 | 0 | 0 |
| `seal3` | 230 | 230 | 0 | 0 |
| `vault3` | 207 | 207 | 0 | 0 |
| `pq_share` | 156 | 129 | 27 | 0 |
| `unlock` | 124 | 124 | 0 | 0 |
| `pq_identity` | 121 | 121 | 0 | 0 |
| `seal` | 118 | 118 | 0 | 0 |
| `rng` | 31 | 31 | 0 | 0 |
| *Subtotal* | *4735* | *4674* | *61* | *0* |
| **Other: the crate root** | | | | |
| `lib` | 70 | 70 | 0 | 0 |
| *Subtotal* | *70* | *70* | *0* | *0* |
| **Total (Rust files)** | **21407** | **18890** | **2517** | **0** |

Data files in `src`, not counted above:

- `words/bip39-english.txt`: 2048 lines

### The rest of the workspace

| Part | Files | Lines | Code | Tests |
|---|---:|---:|---:|---:|
| `vulti-core/tests` | 31 | 11368 | 0 | 11368 |
| `vulti-ffi/src` | 10 | 11664 | 7981 | 3683 |
| `vulti-ffi/tests` | 1 | 475 | 0 | 475 |
| `vulti-net` | 4 | 704 | 704 | 0 |
| `vulti-relay` | 1 | 474 | 337 | 137 |
| `vulti-host` | 1 | 226 | 226 | 0 |

## Binary sizes

`scripts/sizes.sh`, in bytes.

These are the libraries lying in `../vulti-new/bindings` when the script
ran. They were built in that clone from a working branch (it was on
`two-vaults` when this was written), not from the pin, and nothing records which
commit each came from: **unknown build**. Read them as the order of
magnitude, not as the pin's sizes.

| Library | CPU | Bytes | Stripped | Built from |
|---|---|---:|---:|---|
| `VultiFFI.xcframework/ios-arm64-simulator/libvulti_ffi.a` | arm64 | 74621312 | 17565768 | unknown build (2026-12-24 15:37) |
| `VultiFFI.xcframework/ios-arm64/libvulti_ffi.a` | arm64 | 74637368 | 17576616 | unknown build (2026-12-24 15:36) |
| `VultiFFI.xcframework/macos-arm64_x86_64/libvulti_ffi.a` | x86_64 arm64 | 151147008 | 36479608 | unknown build (2026-12-24 15:38) |
| `VultiFFI.xcframework/watchos-arm64_arm64_32/libvulti_ffi.a` | arm64 arm64_32 | 139255048 | 35453144 | unknown build (2026-12-24 15:38) |
| `VultiFFI.xcframework/watchos-arm64-simulator/libvulti_ffi.a` | arm64 | 74559320 | 17557792 | unknown build (2026-12-24 15:38) |
| `jniLibs/arm64-v8a/libtailcat.so` | ARM aarch64 64-bit | 17235728 | n/a | unknown build (2026-12-24 15:43) |
| `jniLibs/arm64-v8a/libvulti_ffi.so` | ARM aarch64 64-bit | 8614048 | n/a | unknown build (2026-12-24 15:39) |
| `jniLibs/arm64-v8a/libvulti_net.so` | ARM aarch64 64-bit | 8531016 | n/a | unknown build (2026-12-24 15:43) |
| `jniLibs/armeabi-v7a/libtailcat.so` | ARM 32-bit | 16429184 | n/a | unknown build (2026-12-24 15:43) |
| `jniLibs/armeabi-v7a/libvulti_ffi.so` | ARM 32-bit | 6572876 | n/a | unknown build (2026-12-24 15:39) |
| `jniLibs/armeabi-v7a/libvulti_net.so` | ARM 32-bit | 5456536 | n/a | unknown build (2026-12-24 15:43) |
| `jniLibs/x86_64/libtailcat.so` | x86-64 64-bit | 18470224 | n/a | unknown build (2026-12-24 15:43) |
| `jniLibs/x86_64/libvulti_ffi.so` | x86-64 64-bit | 9408152 | n/a | unknown build (2026-12-24 15:40) |
| `jniLibs/x86_64/libvulti_net.so` | x86-64 64-bit | 9478040 | n/a | unknown build (2026-12-24 15:43) |
| `libvb_harness.dylib` (Rust reference behind the seam) | arm64 | 644256 | 501096 | this repo, pin e11f4134, release with LTO |

No llvm-strip on this machine: the Android libraries' stripped sizes are n/a.

What these numbers are not:

- A static library (`.a`) holds every object file and, unstripped, its
  debug info. An app that links it keeps only what it calls, so the app
  grows by far less than the stripped figure.
- `libtailcat.so` and `libvulti_net.so` are the network stacks, not the
  core. Only `libvulti_ffi` holds code this port would replace.
- `libvb_harness.dylib` is the library the Blood module's own library is
  compared with: the three `usage` operations behind `seam/usage.h`, with
  serde_json and Rust's standard library, and nothing else of Vulti (LTO
  drops the rest).

## Speed

`cargo run --release --bin baseline`: the `usage` seam, macOS arm64,
release build, median and fastest of 41 runs after 5 warm-up runs.

| Operation | Input | Output | Implementation | Median | Fastest |
|---|---:|---:|---|---:|---:|
| `add`: parse a full record (2,000 entries, 20,000 cells), add 200 uses, write it | 230428 B | 223755 B | Rust, direct | 2.154 ms | 2.019 ms |
| `add`: the same | 230428 B | 223755 B | Rust, C seam | 2.031 ms | 1.977 ms |
| `summary`: 3 full records | 672097 B | 103167 B | Rust, direct | 6.588 ms | 6.463 ms |
| `summary`: the same | 672097 B | 103167 B | Rust, C seam | 6.731 ms | 6.585 ms |
| `entry`: one entry in 3 full records | 672113 B | 116 B | Rust, direct | 5.714 ms | 5.581 ms |
| `entry`: the same | 672113 B | 116 B | Rust, C seam | 5.774 ms | 5.619 ms |

The "C seam" rows are what a Blood module is timed against: the same
calls through the C symbols. The seam itself costs nothing measurable
here (the differences are within run-to-run noise). One machine, one run
of the benchmark: treat a difference under about 10% as noise.

Only `usage` is timed. Benchmarks for the later phases (the picture key,
unlock, a big vault's sync) are added in the phase that ports them.

## Safety

The baseline is the test suites that exist at the pin. They are what a
Blood module has to pass, through the seam, to count as the same.

| Suite | Files | Lines | `#[test]` functions |
|---|---:|---:|---:|
| `vulti-core/src`, in-file tests | 16 | 2,517 | 95 |
| `vulti-core/tests` | 31 | 11,368 | 212 |
| `vulti-ffi/src`, in-file and `*_tests.rs` | 5 | 3,683 | 69 |
| `vulti-ffi/tests` | 1 | 475 | 8 |
| `vulti-relay`, in-file tests | 1 | 137 | 8 |

Also at the pin: 9 fixture and known-answer files under
`vulti-core/tests` (`known_answers.json`, authenticator exports), and the
app-level flows and verification material (`flows/`, `verification/`),
which this repo does not use yet.

**None of these suites was run for this report.** The counts come from
reading the pinned sources. Whether they pass at the pin on this machine
is not recorded here.

For phase 1 the relevant part is small: `usage` has 231 lines of code and
63 lines of in-file tests (3 test functions), and no file in
`vulti-core/tests` is named for it.

Not measured, because there is no Blood code yet: uses of `std.Unsafe`
and FFI in Blood modules, differential fuzzing between the two
implementations, and ownership-checker problems met.

## Open items before phase 1

- **Blood is not installed.** Its installer is a script fetched from
  GitHub and run locally; the owner of this machine installs it. Until
  then nothing in `blood/` can be compiled, and the Blood version to pin
  is not chosen.
- **The seam header is provisional.** `seam/usage.h` follows what Blood's
  FFI guide says an exported function takes (`[u8]` as pointer and
  `size_t`, an `i32` result). It has not been checked against the real
  toolchain.
- **Real per-slice sizes need linking into `vulti-ffi`.** This repo can
  compare the Blood module's library with the Rust reference's, and
  measure Blood's fixed runtime cost. What an iPhone or Android app
  actually gains or loses is only known once a Blood library is linked
  into `vulti-ffi` and the app slices are rebuilt, which happens the first
  time a module moves into the main repo.
- **The size baseline is of an unknown build.** Rebuild the bindings from
  the pin (or record the commit when they are built) before those rows are
  used in a gate.
- **No ELF strip tool on this machine.** The Android libraries' stripped
  sizes are n/a until an `llvm-strip` is available (the Android NDK has
  one).
- **Vulti's own suites were not run for this report** (see "Safety").
  This repo's own tests were: `cargo test`, 9 passed (5 seam, 4 vectors),
  0 failed.
- **A possible overflow in the reference, not tested.** `usage.rs` adds
  `KEEP_DAYS` to a day read from a record without a check
  (`*d + KEEP_DAYS < today`), so a day near `u32::MAX` in a record would
  likely panic in a debug build and wrap in a release one. The vectors
  keep days small. Decide what the right answer is before the Blood port
  has to copy it.
