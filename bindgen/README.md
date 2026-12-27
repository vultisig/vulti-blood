# bindgen: Swift and Kotlin wrappers for the Blood modules

A prototype. `vbgen` reads one schema per module (`schema/`, the format is in
[SCHEMA.md](SCHEMA.md)) and writes the C header, the Swift wrapper and the
Kotlin wrapper, so that app code calls a module as it calls UniFFI today:

```swift
let e = try VBUsage.entry(records: records, id: id, now: now)      // Swift
```
```kotlin
val e = VbUsage.entry(records, id, now)                            // Kotlin
```

## Running it

Python 3.11 or later, nothing else.

```sh
vbgen check  schema/usage.toml ../seam/usage.h   # the schema and the seam agree
vbgen c      schema/usage.toml -o out            # vb_usage.h
vbgen swift  schema/usage.toml -o out            # VbUsage.swift, VBRuntime.swift, CVbUsage/
vbgen kotlin schema/usage.toml -o out            # VbUsage.kt, VbUsageJna.kt, VbUsageJni.kt, jni/...
run-tests.sh                                     # generate, build, test (macOS; build/ holds it all)
run-tests.sh bench                               # the overhead per call
check-vectors.sh <lib.a|.dylib|.so> <prefix> <vectors> <work> <module> ...   # do the schemas still say what the seams do?
```

Schemas exist for `genpass`, `usage`, `login_page`, `code_import`, `behind`,
`list_model`, `health`, `totp`, `item` and `password_import`. `run-tests.sh` runs
the first four. `scripts/build-desktop.sh` runs `check-vectors.sh` in Kotlin for nine
(`password_import`'s `ask`, `plan` and `not_in` have no vectors of a single call; whole
imports are compared in the Vulti branch's `BloodTest`).
`scripts/build-apple.sh` runs `check-vectors.sh` on every build, for the seven
modules in the Mac app's library: all but `usage` and `code_import`.

**Swift.** Compile the `.swift` files into one target with `-I out/CVbUsage`
and link the library. Vulti's Apple apps link the core statically. Then build
each module with `blood build m --emit staticlib --rt-prefix vb_m` and
generate with `--link static`. Without the prefix two Blood archives cannot be
linked into one program (601 duplicate symbols for `genpass` and `usage`).

An app that uses several modules is better off with one archive of them all,
one runtime in it: `scripts/build-apple.sh` makes it, with `--rt-prefix NAME`
here and there. The modules then share a `VBLibrary`, so a thread enters the
runtime once. `--condition NAME` puts every Swift file inside `#if NAME`.

**Kotlin.** An app with several modules: `--native jna --library NAME`, one shared
library of them all with one runtime (`scripts/build-desktop.sh` makes it), found as
`libNAME` or `-Dvb.library.NAME=<path>`. A library that is not there throws
`VbNoLibrary`, once found missing without another look.

For one library a module: `--native jna|jni|both`, `--package NAME`. JNA finds
`libvb_usage` by `jna.library.path` (or `-Dvb.library.usage=<path>`). JNI needs
the shim, one for each module:

```sh
aarch64-linux-android31-clang -shared -fPIC out/jni/vb_usage_jni.c -L<dir> -lvb_usage -o libvb_usage_jni.so
```

(off Android add the JDK's `include` and `include/<os>`). The JNA backing passes
`size_t` as a Long, so it is for 64-bit only: the watch app also ships
`armeabi-v7a`, and there it must be JNI.

## What a call does

1. Strings pass their UTF-8 as it is; structured inputs are framed into a
   buffer that is wiped afterwards.
2. The thread enters the library's runtime once (`blood_thread_enter`).
3. The C function gets the thread's own output buffer, 64 KiB at first. On
   `VB_TOO_SMALL` it doubles and the call runs again. A buffer over 4 MiB is
   given back afterwards.
4. The trap record is read. A code, or a result of 0 bytes, throws `VBTrap`
   (`VbTrap`) with function, code and message. The message can hold values of the
   call, secrets too: printing or logging the error shows function and code only.
5. The result is decoded strictly: a length past the end, bytes left over, a
   bool of 2, an unknown tag or text that is not UTF-8 throw
   `malformedResult`. The buffer is wiped of the result. `-3`, from a library
   that holds objects, throws `notHeld` (`VbNotHeld`): no such object, or no
   room for one more.

Not wiped: the `String`, `Data` and arrays the app itself holds. UniFFI is no
better here. Kotlin frames its inputs in direct buffers, a few for each thread,
which JNA and the shim pass by address, so there is no copy of them; they are
wiped after the call. A Kotlin record's `toString()` is its type's name.

**Which trap record.** Every Blood library exports the same `blood_*` names
over a record of its own. An app that links several and calls
`blood_last_trap_code()` reads one library's record for all. So the Swift
runtime looks the names up in the image that holds the module's functions
(`dladdr`, `dlopen`, `dlsym`), JNA asks the library's own handle, and each JNI
shim is linked to one library.

## Tests

`tests/cases.py` turns the four modules' golden vectors into one list. Both
test programs run every case the types can express through the typed wrappers,
frame the answer again and compare it with the golden bytes.
`check-vectors.sh` does the same for any module, in Swift (an archive) or in Kotlin
over JNA (a shared library), with a driver that is generated (`vbgen answers --lang`), so a new schema needs only a reader of its
vectors in `cases.py`. It fails on a wrong answer, on a case that has a result
but whose input the schema does not take, and on a function no case ran.
`run-tests.sh` goes on:

- answers written out by hand, so that a mistake made the same way in reading
  and writing does not pass;
- a 160,013-byte result past the 64 KiB buffer; `nil` and thrown "none";
- traps: a null pointer with a length, and (Swift) `out` overlapping an input;
- the last result gone from the buffer; 200 threads over two libraries;
- `tests/echo.toml` over `tests/echo.c`: every type and way of passing in the
  schema, names that are keywords, errors with payloads, malformed results.

The programs run over the Blood libraries (Swift also linked statically,
Kotlin over JNA and over JNI) and over the Rust reference, unchanged.

A case is "not expressible" when a scalar is out of its type's range, or an
input is not UTF-8 or does not frame: the types rule it out. Of these only
some `usage` cases have an answer, 15 with notes that are not UTF-8.

Not run: anything on a device, an emulator or iOS. The JNI shim ran on macOS.
With `ANDROID_NDK_HOME` set the script also builds the Blood libraries and the
shims for Android arm64 and links them, without running them. No app target
was built.

**Blood 0.0.22 has one Android target, `android-arm64`.** Vulti's phone app also
ships `x86_64` and its watch app `armeabi-v7a`: neither can be built from Blood
today, whatever the bindings do. (Compiled for `armeabi-v7a`, the shims
themselves are fine.)

## Overhead

Nanoseconds a call, median of 101 runs (the fastest in brackets), on an
Apple-silicon Mac **with other builds running, load average about 145**: take
the fastest, and only as an order of magnitude. "Added" is the wrapper less
the bare call; the two ran by turns. For Swift the bare call is C. For Kotlin
it is the backing alone, with its arrays ready made, so compare it with the C
column too.

| Blood libraries | C from Swift | Swift adds | JNA alone | Kotlin adds | JNI alone | Kotlin adds |
|---|---|---|---|---|---|---|
| a C function of no work | 2 (2) | 68 (42) | 152 (143) | 8 (8) | 45 (42) | 13 (15) |
| `genpass.password_bits`: three scalars, a u32 | 28 (26) | 49 (44) | 193 (179) | 60 (47) | 77 (71) | 15 (13) |
| `login_page.open`: two short strings, one back | 195 (180) | 157 (137) | 530 (457) | 1878 (359) | 316 (308) | 594 (366) |
| `usage.summary`: 3 records in, 1 entry back | 864 (784) | 605 (566) | 1077 (1009) | 945 (895) | 998 (941) | 1109 (824) |
| `usage.summary`: 5,000 entries back (160 KB) | 686 µs (636) | 326 µs (320) | 999 µs (661) | 6538 µs (789) | 802 µs (740) | 908 µs (733) |

So the fixed cost is about 0.05 µs in Swift, 0.2 µs over JNA and 0.07 µs over
JNI; the rest is making strings and objects, about 0.06 µs an entry in Swift
and 0.15 µs in Kotlin. UniFFI was not measured beside it.

The Kotlin numbers above are from before its inputs were direct buffers. Now,
with a load of about 10 (medians): a C function of no work 100 ns over JNA and 27
over JNI, 104 and 35 with the wrapper; `password_bits` 158 and 52; `login_page.open`
520 and 306.

## What UniFFI gives that this does not

### Objects that hold state (`UnlockedVault`, `KeyShare`, `SetupSession`, ...)

The largest gap: about twenty classes in today's bindings. In seam terms an
object is an opaque u64 handle into a table inside the library:

```c
int32_t vb_vault_open(<inputs>, uint8_t *out, size_t out_cap);            /* writes u64 handle */
int32_t vb_vault_entry(uint64_t handle, <inputs>, uint8_t *out, size_t out_cap);
int32_t vb_vault_close(uint64_t handle, uint8_t *out, size_t out_cap);    /* writes u8 1; VB_NONE: not open */
```

- A handle is a slot number and a generation (u32 each), never an address. A
  closed or made-up handle is `VB_NONE`, and the wrapper throws `VBClosed`.
- `close` wipes the state. Swift: a `final class` with `close()`, and `deinit`
  as the net. Kotlin: `AutoCloseable`, for `use { }`, with a `Cleaner` as the
  net. For keys the apps should close on lock, not wait for either.
- One lock for each slot, so that two threads on one object queue and two
  objects do not; `close` waits for a running call.
- The wrapper's retry repeats the call, so **a call that changes the object must
  not have changed it when it says `VB_TOO_SMALL`**: work out the result, check
  its size, then commit. Otherwise a repeated `add` adds twice. A call that
  cannot do this keeps its result in the slot, returns the size, and a second
  function copies it out.
- After a trap the object may be half changed: the slot is poisoned, and every
  later call on it throws until it is closed.
- Schema: `[objects.Vault]` with `open`, `close` and functions that take
  `self`. Open: whether Blood allows such a process-wide table without
  `std.Unsafe` and across threads. That needs an experiment first.

### Callbacks (`DeviceKeyProvider`, `IdentityKeyProvider`)

Two ways. The first fits the seam's rules, so it comes first:

- **Turn it inside out.** The operation is an object that says what it needs:
  `step(handle, reply)` returns either `u8 0` and the result, or `u8 1`, a
  request number and a framed request ("sign these bytes with the device key").
  The wrapper runs the app's protocol/interface and calls `step` with the
  reply. No foreign code ever runs inside a Blood frame, a user's fingerprint
  prompt holds no lock, and the vectors can test it.
- **A C function pointer** `(uint64_t context, const uint8_t *request, size_t
  request_len, uint8_t *reply, size_t reply_cap) -> int32_t`, with the seam's own
  results. Only where a loop calls back very often. The app's error must come
  back as a code, never as an unwinding exception; the callback must not call
  the library again, as the wrapper's buffer is in use.

### Async

UniFFI polls Rust futures. Nothing in the seam needs that: the work is CPU
work. Generate `async` (Swift) and `suspend` (Kotlin) versions for functions
marked `slow = true` that run the plain call on a background executor
(`Dispatchers.Default` is the app's to pass in; the runtime has no dependency).
Cancelling needs a handle: `vb_m_cancel(handle)` sets a flag that the loop
reads. Network and disk stay with the app, by way of `step` above.

### Errors with typed payloads

Generated already, where the seam writes them: a tag byte, then the error's
fields (`throws`, `kind = "error"`; `code_import` uses it, `echo` with
payloads). What is missing is in the seams: most fold every error into `-1`,
so the app cannot tell "wrong passphrase" from "damaged file". Rule proposed:
**an operation that fails in more than one way writes a status byte first, and
`-1` is only for input that no correct caller sends.** `usage.add` also uses
`-1` both for "nothing new" and for "`prev` is not a record".

### Smaller things

Types shared between modules, maps, default arguments, a version check at load
(UniFFI checks a checksum of each function: a `vb_m_schema_hash` export
generated from the schema would do), `equals` by content for Kotlin records
that hold a `ByteArray` (by identity now, as in UniFFI).

## Beside UniFFI in one app

Nothing clashes by name: symbols are `vb_*` against `ffi_*`/`uniffi_*`, types are
nested (`VBCodeImport.Totp` against UniFFI's `Totp`), Kotlin has its own package,
and each side has its own buffers. So one module at a time:

1. Ship the module's library beside the Rust one. The app still calls UniFFI.
2. Put one file between the two: a function with UniFFI's name and types that
   calls the wrapper and converts. Call sites do not change. Records with the
   same fields convert by a line each; the generator could write these too.
3. In debug and beta builds call both and compare, and report a difference by
   function name only, never by value. Answer with Rust's.
4. Answer with Blood's; on `VBTrap` fall back to Rust and report it.
5. Remove the Rust function from the FFI. Then the call sites can use the new
   types directly and the file between goes.

Memory never crosses between the two. A UniFFI object (`UnlockedVault`) cannot
be handed to a Blood function, so state moves as a whole: the pure functions
first, the objects last. One Blood library with all modules, not one for each,
is what an app should ship in the end: one runtime, one trap record.
