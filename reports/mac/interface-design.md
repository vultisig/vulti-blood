# How the Mac app's Swift would call Blood

2026-12-26, Blood 0.0.22. A proposal and an experiment: nothing ships, and no cryptographer has reviewed the ports. Claims about Blood
marked ✓ are rechecked by `mac/probes/run.sh` (12 refusals, 11 checks, all as said, Linux x86-64). Nothing here ran on a Mac.

## Recommendation

**Route (a): keep the Swift API that UniFFI generates, and answer its functions from Blood behind it.** The app's 294 calls stay as they
are, both cores can be in one build, and each function can be compared with the Rust on the same input before it is trusted.

**Decide first how state is kept.** Blood cannot hold objects for Swift the way the Rust does. That, not the number of functions, is what
makes this hard. The proposal is under "Objects".

## The C boundary

One static library, one header, plain C. It follows the seam this repository already has (`bindgen/README.md`), whose Swift generator ran on a
Mac on 2026-12-24.

```c
int32_t vb_mac_totp_code(const uint8_t *totp, size_t totp_len, uint64_t unix_seconds,
                         uint8_t *out, size_t out_cap);
/* > 0  bytes written    -1  no result    -2  out is too small, nothing written    0  it trapped */
```

| Question | Answer |
|---|---|
| Input | Pointer and length. Records are framed: integers little-endian, texts and lists with a u32 count in front |
| Output | Into the caller's buffer. The Swift runtime keeps 64 KiB a thread and doubles it on -2 |
| Who frees | Each side its own. No pointer crosses to be freed, and none is kept after a call |
| Asking again after -2 | Only for a call that changes nothing. A call that draws random bytes, or changes state, must check the room **first**: a password asked for again until it fits would favour short words |
| Strings | UTF-8 with a length, checked on entry |
| Errors | The result starts with a byte: 0, or an error's number and its fields. Swift gets `VultiError.Malformed(reason:)` as before |
| Version | `vb_mac_interface_version()`. Another number than Swift was written for: use the Rust |

The schema (`mac/blood-ffi/schema/*.toml`) is the single source of the header and the Swift.

## Objects

> **Corrected 2026-12-26: the first claim below is wrong.** Blood 0.0.22's standard library has a handle table, `std.hot` (not in its FFI guide; I
> missed it). `mac/probes/handles`, run from C on both back ends, 12 checks passed: an object with lists on the heap stays between calls behind a `u64`; a handle
> that is stale, made up or of another type is refused without a trap; `box_new_shared` ones may be used from any thread.
> **This makes ways 1 and 2 fallbacks, and key shares need not be in Swift's memory.** Its limits, all seen in that run:
> - **A second thread is refused as busy, not made to wait** (over half of 400,000 calls from 4 threads). The Swift class needs a lock of its own.
> - **A trap while an object is lent loses it for good**: it answers no more, cannot be freed, and so is never wiped. The app must treat that as a lock.
> - 65,536 slots in the process (65,532 more were made, then a trap with code 5).
> - **Wiping is not by itself.** `wipe.c` searched the process's memory for 32 made-up bytes held in an object: one copy while it lives; after a plain
>   drop **still there**; after `box_retire_wipe` none (both back ends). It wipes the object's own cell only: lists and texts it points to are the type's to wipe.
>   Registers were not looked at, and a copy in pieces would not be seen.
>
> **For the 145 stateful calls:** all 20 kinds of object can be a `u64` in a Swift class, with one lock, whose `close` and `deinit` retire it with a wipe. No whole vault
> read again on each call (why way 2 was there), no thread per vault, no key shares in Swift. **I would build that way**; callbacks stay as below, and a callback made while
> an object is lent must not come back to that object (it would be refused as busy). Not tried: arm64, a real port's object, `box_new_shared` with a type that is not `Portable`.
> `tools/blood-swift` was compared with our generator by the upstream-0.0.23 session (`reports/fork/upstream-0.0.23/blood-swift.md`; not rechecked here): **keep vbgen**. It
> refuses 17 of 26 of this schema's functions, wipes no buffer, and calls a function twice for a text or bytes result, which is wrong for one that draws random
> bytes or uses a nonce. Its handle class (one lock, close once, `deinit`) is a model for ours.
>
> The unlock step is not built and waits for the owner and a cryptographer; this changes what to ask them. The rest of this section is as first written.

vulti-ffi gives Swift 20 kinds of object. Blood 0.0.22 can keep nothing between calls ✓: it has no global variable, no constant that can
change, and no way to hand C the address of a value it owns. **So the handle table sketched in `bindgen/README.md` cannot be written in Blood.** Three
ways remain:

| | How | For |
|---|---|---|
| **1. Swift keeps the bytes** | The object is a Swift class holding the state as bytes; each call takes them and, if they change, gives new ones ✓ | 17 small ones: `KeyShare`, `SshShare`, `SshSignSession`, `SetupSession`, `ReshareSession`, `HiddenPicture`, `EmergencyKey`, `Vault`, `VaultSlot`, `SecureSession`, `SessionInitiator`, `SessionResponder`, `QuickStore`, `QuickKeyMemo`, `ActivityBox`, `LoginImport`, `IndexPick` |
| **2. A call that stays** | Swift gives a thread to one Blood function, which keeps the state in its own variables and asks Swift for the next request ✓ | 3 large ones: `UnlockedVault`, `VaultLog`, `EntryIndex` |
| 3. A C file beside it | C holds a table of byte blocks | Adds nothing over 1 |

**Why the three large ones need 2.** By way 1 every call would read the whole vault again. The test export of `blood/sync` works that way today.

**Rules for way 1.** One lock an object. The new state is stored before the result is used. One-use state (SSH nonces, the pairing
initiator) is wiped from the class *before* the call that uses it, so that a failed call cannot be repeated with the same nonce. After a trap the object is
dead: a trap half way leaves state half changed ✓.

**What way 2 costs.** One thread for each open vault, and requests in a queue. The Rust lets two threads read one `UnlockedVault`; this would not. A
trap ends the function and the state with it ✓, which the app should treat as a lock. Its behaviour under Swift's threads is untried.

## Secrets

| | Today, UniFFI | Proposed |
|---|---|---|
| Input frames | freed as they are, but for the importer's | wiped by the Swift runtime after the call |
| Output buffer | freed as it is | wiped after decoding |
| Swift `String` and `Data` | cannot be wiped, or are not | the same: no gain |
| Object state | in the Rust, wiped where a type says so | way 1 puts **key shares and session keys in Swift's memory**, where today they stay in the Rust's. Hold them in one block that is wiped on `close` and `deinit`, never in `Data` |
| Copies on Blood's stack and in registers | | as each port's report says. `@scrub` (compiler fork) clears marked functions' frames and registers. Marks stay in scripts; the ports stay buildable with 0.0.22 |
| After a trap | | **nothing is wiped or freed.** 200 traps holding 1 MiB each left 201 MiB ✓. `@scrub` does not cover it; the fork's `trap-wipe` covers what is registered |

What crosses should be only what is needed: health gets no notes, keys or files, just whether there is one.

## Threads, callbacks, traps

- **Any thread may call**, without registering first ✓. The trap record is the thread's own ✓: read it at once, on the same thread, as the generated Swift
  does.
- **Stack.** Blood does not catch an overflow: the process is killed by a signal ✓. macOS gives a thread that is not the main one 512 KiB. The first slice used
  18 KiB at most in a test on a stack of that size. **Measure every later export this way**, those with elliptic curves and ML-DSA above all.
- **Callbacks.** An export cannot take a function pointer and call it ✓. It can call a C function known by name, which Swift provides with `@_cdecl`, and that one may
  call Blood again ✓. Pass a number that names the Swift object. The host's function must return a code and never throw. 20 of the app's calls need this.
  Where the point is known beforehand, two calls (plan, finish) are better: no user's fingerprint is then waited for inside Blood.
- **Traps.** The call returns 0, the app goes on, the next call works ✓. A trap in a call made from inside a callback stops at that inner call ✓. The wrapper
  then asks the Rust and logs the function's name and code, never its input. For a call that changes something there must be no second try: throw.
- **Cost.** An empty export took 5 to 6 ns here, with `blood_thread_enter` or without ✓. The coordinator's figure is 15 to 20 ns for the whole of entering and leaving.
  Either is far below what framing costs (about 50 ns in Swift, measured in `bindgen/README.md`).

## What Blood 0.0.22 cannot do

| Needed for | Not there | How checked |
|---|---|---|
| Handles | a global that can change (`static`, `let`, an atomic `const`) | refused ✓, but `std.hot` has handles: see "Objects" |
| Handles | `Box` or `Shared` as a C result, in a union, or written through a pointer | refused ✓ |
| Callbacks | an export that calls a function pointer it was given | refused ✓ |
| Errors | `fails` on an export; `str` as a result | refused ✓ |
| Random bytes, time | `needs` on an export. It may provide the service itself, as the generator does | refused ✓ |
| **Intel Macs** | `--emit staticlib` for `macos-x64`: refused. `--emit cdylib`: fails here too | ✓, and `reports/phase-5/slice.md` on a Mac |
| Safety | catching a stack overflow; wiping or freeing after a trap | run ✓ |
| One library of many packages | exporting a dependency's `@export`: refused, by `slice.md`. So the files are put in one package | not rechecked |
| macOS 14 | its own floor is 15; `MACOSX_DEPLOYMENT_TARGET=14.0` builds, by `slice.md`. Not run on 14 | not rechecked |

## Packaging

- **arm64:** `mac/blood-ffi/build.sh` on a Mac gives `libvulti_blood.a`. On Linux the compiler gets as far as Apple's linker and stops there.
- **x86-64:** none. A universal archive is `lipo -create` of two, and there is only one. Until Blood has the target, the Intel half of the app must keep the Rust,
  by `#if arch(arm64)`, or the experiment is built for arm64 alone, as proposed here.
- **XCFramework:** `xcodebuild -create-xcframework -library libvulti_blood.a -headers <folder of vb_mac.h and module.modulemap>`. **Not for the app yet:**
  `apple/project.yml` records that two frameworks' `module.modulemap` collide in `include/`. Link the archive by path, as tailcat is.
- **Module map:** four lines, `mac/swift/Sources/CVbMac/`.
- **One runtime:** every Blood archive carries one. `--rt-prefix vulti_blood` keeps its names apart; use one archive for all modules.

## The two routes

| | (a) Keep the generated API | (b) A new, thinner API |
|---|---|---|
| Changes in the app | none at the call sites; ten functions renamed in a generated file | 294 callables at about 900 call sites |
| Comparing with the Rust | the same input to both, in the running app | needs an adapter, which is route (a) |
| iPhone, watch, Android | unaffected | two APIs to keep, or all change |
| Cost of conversion | each record is converted twice: UniFFI type, Blood type, frame | once |
| Fits Blood | way 1 and 2 are hidden in classes of the same name | could be shaped round them |
| UniFFI | its types must stay until the last user moves | could go early |

(b) is the better API, and the right one if the Rust ever leaves the Mac app. Now it would spend the effort on the app before anyone knows whether the Blood core
is wanted. (a) can be taken out again by removing three files.
