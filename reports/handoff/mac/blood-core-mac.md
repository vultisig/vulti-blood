# The Blood core on a Mac: builds, compiles, agrees with the Rust

2026-12-26, Apple silicon, macOS (Darwin 25.6), Apple clang 21, Swift 6.4.2, rustc 1.100.0. Compiler: the fork, `blood 0.0.23 (#a6b7e1c4)`. Rust: `vulti-ffi` at `3f6bfc16`.
Test data only, made here. Nothing was launched but test programs. No cryptography, format or random generation was changed.

- **The library builds first time**, no change to it, no compiler warning: 184 functions, 5.7 MB, 9.6 s.
- **The Swift compiles with no fix from me.** (The one error the app build met, a field named `public`, was already mended in `binding.py`.)
- **Differential: 5,938,146 cases, 1,187,638 damaged arguments, 0 wrong, 0 traps**, two seeds, two back ends. **All 252 broken copies are caught**, 14 of them only after I corrected or rewrote their stale line.
- **Swift against Swift, Blood beside Rust: 455 checks right, 0 wrong.**
- **Residue scans: nothing left** in memory or on the stack once objects are ended. `@scrub` and the trap wipe work on arm64.
- **The Rust leaves its nonce on the stack on arm64 too**, and `vulti-stack.patch` stops it, except for 8 bytes of a key in one case (below). Known issue, now confirmed on Apple hardware; not a new finding.
- **Speed: Blood is faster in 16 of the app's 22 calls measured**, up to 10 times; slower in 6, at worst 2.2 times on calls of 0.4 and 3 µs, and 15% on hiding a picture.
- **Not run:** `BackupTest.swift --backup` (last section).

Two versions were tested. The repository moved while I worked: most was first run at `c48215e6` (174 functions) and then again at `71c5dfac` (184, the one-file drop-in). Numbers are of `71c5dfac` unless marked **(c48)**.

## Decide or mend

| # | What | Where |
|---|---|---|
| 1 | **Blood 0.0.23 ignores a macOS target below 14.4 without a word and builds for 15.0.** The app's floor is 14.0. `build.sh` now sets 14.4 and that works. For 14.0 to 14.3: Blood 0.0.22 honours 14.0 and builds the `c48` library, or the fork is patched | compiler; reproduction below |
| 2 | `mac/differential` does not run on macOS without two small edits (below) | `src/common.rs`, `src/items.rs` |
| 3 | 14 lines of `mac/blood-ffi/broken/*.txt` no longer fit the code (3 of them name `picture_gallery/`, now `picture_key/gallery/`). Not Mac specific: a run ends "NOT as expected" | `broken/entries.txt`, `files.txt`, `items.txt`, `opening.txt` |
| 4 | **Withdrawn: it was the scanner, not the core** (`first-build-attempt-4-stack-ios.md`, step 4). As first written: after `Passkey::assert` and a 16 KiB `zeroize_stack`, 8 bytes of the signing key lay 135 bytes below the call, 20 of 20 runs. That scan was built against the UNPATCHED core (its lock file and output show it), not "with the patch" as this row said. With the mended scanner nothing is found, with no patch, one or both; the old scanner brings the 8 bytes back on the same core. Nothing for the cryptographer here | Rust, `rust-nonce-residue` |
| 5 | Headers still say "NEVER COMPILED" | `mac/swift/README.md`, `App/Core.swift`, `drop-in.sh` |

## Files changed in vulti-blood (not committed)

- `vectors/picture_key.txt`: written again, as `status.md` asks (it names `harness/picture_key/vectors/`; the file is in `vectors/`). 1,062 cases: 954 as before, 108 with other inputs, **no case with the same input and another answer**. With it all of
  `cargo test --release -p vb-picture_key` passes on this Mac (478 s).
- This report. **No wrapper file was changed:** none needed it.

## 1. The library

| Back end | Bytes | `strip -x` | sha256 |
|---|--:|--:|---|
| LLVM 22 (in process) | 5,672,336 | 4,831,952 | `d2343edac736a9d0` |
| Apple clang | 6,435,416 | 5,201,560 | `c1ba86231d696c1d` |

- 184 `vb_mac_*`, the same as the header. At `c48` it was 174, with 5 runtime functions beside them (`vulti_blood_thread_enter`, `thread_leave`, `last_trap_code`, `last_trap_msg`, `cdylib_last_trap`). The "75" of older notes is out of date.
- `strip -S` removes nothing: there is no debug information.
- **(c48)** Everything linked into one C program, dead code removed, stripped: 2,765,984 bytes (clang), 2,646,352 (LLVM 22); an empty program is 16,824.
- The Rust's `libvulti_ffi.a` is 82,729,160 bytes, but that is compiler data and all of std: do not compare. `first-build-attempt-1.md` has the fair figure, inside the app.
- Intel Macs: still refused, as documented.
- Blood takes Homebrew's LLVM only from `/opt/homebrew/opt/llvm`. Here it is `llvm@22`, so without `BLOOD_LIBLLVM` both "back ends" are Apple clang and `run.sh` stops with "the two back ends gave one file".

### Reproduction of the deployment target problem

```sh
# package.blood: Package { name: "mini", version: "0.1.0", ffi: Ffi { symbols: ["mini_*"] } }
# lib.blood:     namespace mini
#                @export("mini_one") pub fn mini_one() -> i32 { 1 }
MACOSX_DEPLOYMENT_TARGET=14.0 blood build mini --release --emit staticlib -o m.a
otool -l m.a | grep minos      # 0.0.23: 15.0.  0.0.22: 14.0.  With 14.4, 0.0.23: 14.4
```

`docs/blood-defaults.md` says so, the compiler does not. The cause is upstream `4cdf1212` (#3683): its locks use `os_sync_wait_on_address`, which came with macOS 14.4 and is linked as a hard need, so such a library would not load on 14.0 to 14.3. A warning would do.

## 2. The Swift

| Check | Result |
|---|---|
| `generate.sh --check` (UniFFI's file of `3f6bfc16`) | generated files unchanged; labels: 0 differ |
| `swift build`, `swift test` in `mac/swift` | 0 errors; 6 of 6 tests |
| `DropIn/vulti_ffi.swift` alone, `swiftc -O`, macOS 14.4 | 0 errors |
| Blood's module beside the Rust's in one program | **455 right, 0 wrong**, on both back ends, three runs each |

The last one calls the same function on both sides with made-up input: sites, codes, health, CSV, imports, IDs, agent messages; files sealed by one and opened by the other; a vault set up by three devices in all 8 mixes of Blood and Rust, each share then read by the other side;
20,000 calls on one object from many threads, none refused. It does not cover all 180 calls; the differential run does the library's side.

**(c48)** The older wrapper files (since replaced) also compiled with no fix: 456 right, 0 wrong, with 0.0.23 and with 0.0.22 at macOS 14.0.

## 3. Differential run against the Rust

`JOBS=6 mac/differential/run.sh 1`, 28 minutes. The same counts on both back ends; 0 wrong and 0 traps in all 56 runs.

| Part | Mac, seed 1 | Mac, seed 2 | Linux, seeds 1 and 2 |
|---|--:|--:|---|
| codes | 30,072 | 30,109 | 60,181 together, the same |
| cosign | 102,698 | 102,943 | 102,646 and 102,943 |
| emergency | 58,889 | 61,356 | 58,865 and 61,362 |
| entries | 120,116 | 120,116 | the same |
| files | 282,500 | 282,500 | the same |
| folders | 70,400 | 70,400 | the same |
| imports | 124,674 | 124,161 | the same |
| items | 226,116 | 226,077 | the same |
| key | 65,538 | 63,913 | 65,525 and 63,952 |
| opening | 24,627 | 25,074 | 24,837 and 25,318 |
| pictures | 1,684 | 1,684 | 3,368 together, the same |
| sessions | 43,943 | 43,411 | 43,685 and 44,306 |
| slice | 261,219 | 261,219 | the same |
| ssh | 71,968 | 71,666 | 71,970 and 74,863 |

- Some parts with random keys have slightly other counts than Linux. I did not look into why.
- Deepest stack: 126 KiB of 512 (`opening`; Linux 165).
- **(c48)** `slice` at four times the size: 1,038,837 cases in each of 4 runs, 0 wrong. Members part Rust, part Blood (`sessions_mixed`): 96 setups, 288 reshares, 2,144 pairs, 0 wrong.
- **Broken copies:** with the 3 `picture_gallery` lines corrected beforehand, the run caught 241 of 252; 11 did not build. By hand: 8 with the file they now live in (`vault/labels` to `sync/v_labels`; `vault/session` to `sync/v_session`; `MAX_ALT_HOSTS` to `actlog/sites`), 1 with a field name mended
  (`u.session.cosigner_pieces(all, 6)`), 2 rewritten for the new `psl` (`s/ || (above & STAR != 0 && marks & NO_STAR == 0)//`). All 11 caught.
- The linker's "reducing alignment of `__DATA,__bss`" comes from `test.c`'s own stack and is harmless.

### The two edits `mac/differential` needs on macOS (offered, not applied)

```rust
// src/common.rs, after getrandom: macOS's OsRng reads this one. Without it: "the random source was not this program's"
#[cfg(all(target_os = "macos", not(speed)))]
#[no_mangle]
pub unsafe extern "C" fn getentropy(buf: *mut u8, len: usize) -> i32 { getrandom(buf, len, 0); 0 }

// src/items.rs, in clock_gettime: `real_time(id, to)` in the place of the Linux syscall, which stays under cfg(not(macos))
#[cfg(target_os = "macos")]
unsafe fn real_time(id: i32, to: *mut [i64; 2]) -> i32 {
    extern "C" { fn clock_gettime_nsec_np(id: i32) -> u64; }
    let n = clock_gettime_nsec_np(id) as i64;
    *to = [n / 1_000_000_000, n % 1_000_000_000];
    0
}
```

## 4. What is left in memory, on arm64

| Check | Result |
|---|---|
| `residue.sh`, 7 programs, 2 back ends | "nothing left behind": every "ended" and "all ended" line is 0 off the stack and 0 on it |
| Control **(c48)**: the overwriting of the stack made 64 bytes | copies do show on the stack, so the scan can see them |
| In the machine code: calls that overwrite after `partial_unlock` **(c48)** | present in all 3 curves, none dropped |
| `mac/probes/handles`, 2 back ends **(c48)** | all ok; after `box_retire_wipe` 0 copies |
| The fork's five test files (`build-macos.md`) | 1, 1, 5, 11 and 36 pass. The first is the trap with a `Secret` alive |
| `@scrub`, a probe of mine | unmarked function: 63 words on the stack, 4 in vector registers. Marked: 0 and 0. Both back ends |
| `mac/probes/run.sh` **(c48)** | 11 of 12 refusals as said. `callback_cfn` is refused too, but 0.0.23 words it otherwise. The script then stops at `#include <malloc.h>`, which macOS lacks |
| `mac/probes/runs/host.c`, by hand | all checks passed, with `malloc/malloc.h` and macOS's own call in the place of `/proc/self/statm`. An empty call costs 4.3 ns. 200 traps that each held 1 MiB: 204 MiB never given back. A stack too deep kills the process (signal 10) |

- The scans read `/proc/self/maps`, which macOS lacks; I gave them the same from the system's own call, in a header outside the repository. macOS clears freed memory itself, so part of "nothing off the stack" may be the system's doing.
- Pieces under 16 bytes and registers are not seen by the scans.
- The ports' own `secrets residue` programs (shares, unlock, seal3, vault3, cosign, emergency) also ran. Called bare, without the library's overwriting, **both** cores leave whole copies of some secrets on the stack. The library's overwriting is what removes Blood's.

### The Rust nonce patch (`rust-nonce-residue/vulti-stack.patch`)

Scratch worktree of `3f6bfc16`, removed since; nothing committed. The tests are for x86-64 only and would have been empty here, so I lifted that line in the scratch copy. Five runs each, dev and release.

| | Without the patch | With it |
|---|---|---|
| Nonce after `Passkey::assert` and `SoftwareIdentity::sign` | **found, both tests fail** (release: 62 and 25 places) | not found, both pass, 5 of 5 |
| All of vulti-core, release | not run | 647 passed, 0 failed, 8 ignored (Linux 643, 0, 8) |

- The test's own control (`it_would_be_seen`) fails in dev builds on arm64, with and without the patch. It passes in release. The failures without the patch show that the search works.
- `harness/nonce-residue`: `SigningKey::sign` leaves the whole nonce for P-256 and P-384; after `zeroize_stack` of 16 KiB none. The one leftover is row 4 of "Decide or mend".

## 5. Speed, a first sample

Fork, LLVM 22 back end, the same machine. Five runs, the median of each run's own median; ratio below 1: Blood is faster. **Runs were started at a one-minute load of 3.7 to 3.97, so the machine was not idle**, and the load rose to about 5 during some.
The Rust is timed without what UniFFI adds in the app, which favours the Rust.

| The app's call (`mac/differential/speed.sh`) | Rust µs | Blood µs | Ratio | Range |
|---|--:|--:|--:|---|
| SetupSession.finalize | 9,621.88 | 911.58 | **0.10** | 0.09 to 0.10 |
| a device's part of a setup | 992.75 | 178.57 | **0.18** | 0.18 |
| generatePassword | 4.41 | 1.09 | 0.25 | 0.25 |
| KeyShare.partialUnlock | 878.42 | 319.12 | 0.36 | 0.36 to 0.37 |
| sealFile, 1 MB | 1,852.21 | 713.25 | 0.39 | 0.38 to 0.39 |
| openFile, 1 MB | 1,830.35 | 709.67 | 0.39 | 0.39 |
| Vault.unlock | 3,185.38 | 1,384.08 | **0.43** | 0.43 |
| Vault.sealEntry | 398.09 | 199.88 | 0.50 | 0.50 |
| createVaultUnlocked | 565.80 | 294.43 | 0.52 | 0.52 |
| an SSH signature by two devices | 1,120.96 | 585.25 | 0.52 | 0.52 |
| passwordHealth, 1,000 logins | 16,168.75 | 11,139.67 | 0.69 | 0.68 to 0.69 |
| parseOtpauth | 0.37 | 0.28 | 0.75 | 0.70 to 0.81 |
| loginsCsv, 1,000 logins | 808.32 | 663.01 | 0.83 | 0.80 to 0.84 |
| KeyShare.fromBytes | 81.19 | 71.15 | 0.88 | 0.87 to 0.88 |
| totpCode | 0.27 | 0.25 | 0.94 | 0.93 to 0.96 |
| planPasswordImport, 1,000 rows | 2,208.90 | 2,083.25 | 0.94 | 0.94 to 0.97 |
| sealEmergencyKey | 56,247.29 | 57,031.75 | 1.01 | 1.01 to 1.03 |
| emergencyGalleryPicture, 1024 x 1024 | 86,924.58 | 91,907.04 | 1.07 | 1.05 to 1.08 |
| EmergencyKey.fromPicture | 123,094.67 | 133,193.21 | 1.07 | 1.07 to 1.16 |
| HiddenPicture.hide, 1024 x 1024 | 2,390,783.96 | 2,733,532.29 | **1.15** | 1.12 to 1.16 |
| Vault.fromBytes | 1.32 | 2.92 | **2.21** | 2.14 to 2.29 |
| siteLabels | 0.18 | 0.40 | **2.24** | 2.10 to 2.30 |

The ports' own benches **(c48, Apple clang back end)**, five runs each at a load of 2.8 to 3.95 at the start; range of the medians over the rows of each:

| Bench | Rows | Blood / Rust |
|---|--:|---|
| shares | 27 | 0.07 to 0.90; `random_scalar` 1.3 to 4.1 (about 0.1 µs) |
| unlock | 9 | 0.38 to 0.86 |
| seal3 | 8 | 0.44 to 0.50 |
| vault3 | 5 | 0.40 to 0.54 |
| cosign | 9 | 0.12 to 0.95 |
| sshroot | 15 | 0.14 to 0.60 |
| emergency | 16 | 0.25 to 1.00 (the five of 56 ms are the slow password hash, equal on both sides) |

One emergency run ended at a load of 8.3; its numbers do not stand out.

`speed.sh` needs `--offline` added here, and the `getentropy` edit must be off while it runs, as above.

## Not run, and why

- **`BackupTest.swift --backup`:** it is part of `VultiHarness`, bundle identifier `org.vulti.harness`, which the rules forbid launching, and I could not show from its sources that it keeps away from the keychain. It also needs tailcat and vulti-net. `status.md` does not ask for it; the only mention is `reports/handoff/cloud/rules.md`.
- **The app itself:** another session's work (`first-build-attempt-1.md`).
- **`secrets taint`, `overwrite.py`:** need valgrind and x86 code. The machine code was read with a script of mine instead.
- **`sync-copies.sh --check`** fails here: macOS `sed` ignores `\b`, so good copies look stale. The benches used the variables that skip it.
- iPhone, Watch, Intel.

## Commands

```sh
export PATH=<folder with the fork as blood>:$PATH BLOOD_STD_STORE=<its std store> BLOOD_CACHE_DIR=<a cache of its own>
export BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1 BLOOD_LIBLLVM=/opt/homebrew/opt/llvm@22/lib/libLLVM-22.dylib; unset BLOOD_DB
mac/blood-ffi/build.sh --target macos-arm64 -o target/mac                # add --clang for Apple's
VULTI_FFI_SWIFT=<UniFFI's file of 3f6bfc16> mac/swift/generate.sh --check
(cd mac/swift && swift build && swift test)
(cd mac/differential && CARGO_TARGET_DIR=../../target/mac-cases cargo build --release --locked --offline -j4)   # with the two edits
JOBS=6 mac/differential/run.sh 1
mac/blood-ffi/residue.sh                                                 # cc with -include <the maps header>
mac/differential/speed.sh target/mac
(cd <the fork's checkout> && unset BLOOD_STD_STORE && blood test compiler/drive/trap_wipe_e2e_tests.blood compiler/drive/scrub_e2e_tests.blood \
    std/rt/trap_wipe_tests.blood std/crypto/ct_tests.blood std/rt/slab_tests.blood)
```

Cargo ran offline, with GitHub's address of vulti replaced by the local clone in a `CARGO_HOME` of its own. At `c48` `build.sh` put `~/.blood/bin` first and took 0.0.22 alone; a scratch copy was edited. `71c5dfac` needs no edit.
`residue_ssh.py` needs Python's `cryptography`, not installed here; a small stand-in (P-256, test keys) was used.
