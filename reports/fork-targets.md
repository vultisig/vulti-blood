# What a Blood fork would need for a full-Blood Vulti

Written 2026-12-25 against Blood 0.0.22. "Probed" means I ran the installed
compiler on this Mac (building the XChaCha20 library, `blood/xchacha`).
"Listed" means the compiler names the target but I could not complete a build
here. Feasibility ratings are judgements from the compiler's behaviour and its
guides; nobody has read the compiler source yet, so treat effort as rough.

## Where Vulti ships today, and what Blood does there

| Vulti target | Rust builds it today | Blood 0.0.22 | Gap |
|---|---|---|---|
| Mac, Apple Silicon | yes | Probed: static and dynamic library build | none |
| iPhone, iPad (arm64, simulator) | yes | Probed: static library builds | none for code; UI below |
| Apple Watch, Series 9+ (arm64) | yes | Probed: static library builds | no UI package for watchOS |
| Apple Watch, Series 4–8, SE, Ultra 1 (arm64_32) | yes | Probed: refused, "Apple app slices are arm64 LP64 only" | **no target** |
| Mac, Intel (x86_64) | yes | Listed. Probed: static library refused; dynamic library failed at link | **no static library** |
| Android phone (arm64-v8a) | yes | Listed. Dynamic library needs the Android NDK, which is not installed here; static library refused | unverified |
| Android emulator, Chromebooks (x86_64) | yes | Probed: not a target | **no target** |
| Wear OS (arm64-v8a) | yes | as Android arm64 | unverified; no UI package |
| Wear OS (armeabi-v7a, 32-bit) | yes | Probed: not a target | **no target** |
| Windows x64 | yes | Listed. Static library refused; dynamic library failed at link here (no Windows linker on this Mac) | unverified |
| Linux x64, arm64 (glibc 2.28) | yes | Listed. Failed here for lack of `llvm-ar` and a Linux linker, which are tools, not compiler limits | unverified |
| Browser extension (WebAssembly) | yes | Probed: wasm library builds | none for code |

Blood's UI package (`pkg/ui`) covers desktop, iOS and the web. Its guide names
no Android, watchOS or Wear OS surface.

## Fork priorities

Ordered by how many users are blocked against how hard the work looks.

### 1. Security features in the compiler (all targets)

Not a platform, but it gates shipping any cryptography in Blood, so it comes
first. Found while porting XChaCha20 and ML-KEM:

- **A way to mark data secret**, with the compiler refusing to branch, index
  or divide on it. Today branch-free source is rewritten freely (masks became
  conditional selects on arm64) and nothing checks the result.
- **Wipes that are guaranteed.** Secrets left in registers cannot be cleared,
  and a trap skips `defer`, so wipes do not run on a crash.
- **A constant-time checker** in `blood test`, so each primitive is rechecked
  on every compiler version and target without reading machine code by hand.
- **IR output for library packages**, which is refused today.

Feasibility: medium to hard. The first two change the language; the checker
and IR output are tooling. Upstream is the right home for these; a fork can
carry the tooling ones.

### 2. Apple Watch arm64_32

Most Apple Watches in use (Vulti's minimum is watchOS 10). The processor has
64-bit registers, so the cryptographic code runs unchanged; pointers and
`long` are 32-bit.

Work: add the target, an arm64_32 runtime (allocation, tasks, any switching
code the effects system uses), C library structure layouts, an audit of
layout assumptions such as the 24-byte string buffer, and static library
output. Must be tested on a real older watch: the simulator is arm64.

Feasibility: medium, a few weeks. LLVM already supports it, and Blood already
handles 32-bit pointers for WebAssembly. Upstream refuses it on purpose, so
expect to carry it until those watches age out.

### 3. Static libraries beyond Apple arm64 and Linux

Needed wherever Blood code is linked into an existing app instead of being the
whole program: Intel Mac, Windows, Android. Until the UI is Blood too, that is
every platform. Dynamic libraries may already work on Windows, Linux and
Android arm64; that needs the right linkers installed to check, and should be
checked before any fork work.

Feasibility: easy to medium. Mostly archive and linker plumbing per platform.

### 4. Intel Mac

The target exists for programs; only library output is missing (see 3). Intel
Macs are aging out, so this may not be worth carrying: the universal binary
can keep a Rust slice for x86_64.

Feasibility: easy once 3 is done.

### 5. Wear OS 32-bit (armeabi-v7a)

True 32-bit ARM, unlike arm64_32: 32-bit registers, so 64-bit limb arithmetic
in the cryptography gets slower and needs retesting for constant time (64-bit
multiplies become library calls or multi-instruction sequences).

Feasibility: hard. New runtime port plus a real performance and timing review
of every primitive. Lowest value: recent Wear OS watches are arm64. Recommend
leaving this on Rust or dropping 32-bit Wear OS.

### 6. Android x86_64

Emulators and a few Chromebooks. Matters for development and testing more
than for users.

Feasibility: medium (a new Android ABI on an architecture Blood already
supports elsewhere). Low priority; the emulator slice can stay Rust.

### 7. UI surfaces: Android, watchOS, Wear OS

> Corrected 2026-12-25: Blood already has an Android surface, in the 0.0.22
> release too; its guide omits it. Apple Watch cannot have a Blood-drawn
> surface at all. See `reports/fork/ui-gaps.md`, which replaces this item.

Outside the compiler, in `pkg/ui`. A full-Blood app needs a surface on each,
with accessibility, system autofill and passkey hooks. These are large pieces
of work and are better done upstream or as packages than in a compiler fork.

Feasibility: hard, and the largest item on this list by far. Until it exists,
those platforms keep native UI over a Blood core.

## What needs no fork

Mac (Apple Silicon), iPhone, iPad, Apple Watch Series 9+, and the browser
extension's WebAssembly all build today. A full-Blood Mac app on Apple Silicon
is blocked by the cryptography ports and item 1, not by a missing target.

## To check before committing to a fork

- Install the Android NDK, a Windows linker and `llvm-ar`, then rerun the
  probes for Android arm64, Windows and Linux. Several "unverified" rows may
  turn out to need nothing.
- Read the compiler source for the arm64_32 refusal and the static library
  restriction, to replace the estimates above with real ones.
- Ask upstream about arm64_32 and a secret type. Their answers set how long a
  fork would live.
