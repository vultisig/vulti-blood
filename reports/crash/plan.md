# Readable crashes without a crash SDK

2026-12-27, Linux x86-64. Nothing ships; no cryptographer has reviewed this. **Run on Linux only**: nothing on a Mac,
iPhone, Windows or Android. Fork compilers: `vulti/all-0.0.23` ee537182 (binary `8b9dd3da…`), `vulti/all-0.0.25`
f81cf33e (`90155066…`), both `--dev` builds by upstream's 0.0.23.

**Answer:** it works today. Build with `--symbols`, strip, keep the symbol file. Take 0.0.25: on 0.0.23 the exported
functions have no lines. Missing: a crash record with addresses only (ours to write), and small compiler changes.

## Released app (`vultisig/vulti` 3f6bfc16)

No crash reporting SDK and nothing sent (its privacy page). Android keeps native symbol tables for Play
(`debugSymbolLevel = "SYMBOL_TABLE"`); Apple release builds make a dSYM. About system dumps: sent to the coordinating
session by message.

## What the compiler gives

| Target | `--symbols` | Build id | Checked |
|---|---|---|---|
| Linux x64 | DWARF, own back end and clang, both versions | only with `--symbols` | run |
| Linux arm64 | DWARF | as x64 (read) | objects only |
| macOS arm64 | DWARF in the objects; dSYM by `dsymutil` at the app's link | `LC_UUID` from Apple's `ld` | objects only, both back ends; no link, no dSYM |
| iOS, Android | as macOS, ELF (read in the source) | | not built: no SDK, NDK |
| Windows x64 | **none**: no CodeView, no PDB; `.pdata` only | not looked at | objects only |

At a crash, from the runtime (read in `llvm_crash_unwind.blood`, then run):

| | Program (Linux app) | Library (Mac, Android) |
|---|---|---|
| Trap (bounds, overflow) | text and backtrace on stderr, exit 101, no core | call returns 0; `…last_trap_msg` has kind, function, file:line **and values** (`index 9 … len 4`) |
| SIGSEGV, BUS, ILL, FPE, TRAP, ABRT | signal, **fault address**, up to 64 frames; re-raised, so the system may dump core | **no handler at all** |
| Frames | absolute addresses, names if not stripped; **no load base, no build id** | none |

`BLOOD_BACKTRACE=0` in the environment turns the program's handler off.

**The "crash table".** Two things. (1) The backtrace's names are the ordinary symbol table: stripping removes it, the
symbol file has it. (2) Trap messages' names are `.blood_blame` and its records, inside the binary. `--strip-blame`
removes them, but refuses `--symbols`, and a library trap then says `in ?`, with no address to resolve. **Keep them**:
the source is public, and they are a library trap's only location.

## Measurements

The Mac library (`mac/blood-ffi`, 332 exports, plus one test export) linked whole into a Linux `.so`, stripped, bytes:

| | plain | `--symbols` | `--strip-blame` |
|---|---|---|---|
| 0.0.23 own | 5,526,808 | 5,783,768 | 5,035,400 |
| 0.0.23 clang | 5,557,464 | 5,814,680 | 5,063,432 |
| 0.0.25 own | 5,467,552 | 5,724,704 | 5,122,440 |
| 0.0.25 clang | 5,489,056 | 5,746,144 | 5,141,256 |

- `--symbols` costs 257 kB (4.7%), of which 214 kB is `.eh_frame`. Same `.text` size; on 0.0.23 the instructions differ
  in 1 of 1.1 million (own), 44 (clang), addresses aside. Speed: not timed.
- Symbol file: 19 to 20 MB a build (5.1 to 5.5 MB gzipped).
- Functions without a line: 0.0.23 **337 of 5,383, among them all 332 exports**; 0.0.25 **5 of 5,370, no export**.

A small program (`checks/crash/probe`), bytes:

| own back end | plain | `--symbols`, stripped | symbol file |
|---|---|---|---|
| 0.0.23 | 148,976 | 117,400 | 691,448 |
| 0.0.25 | 214,344 | 122,424 | 720,648 |

Here `--symbols` **does** change the code (0.0.23 `.text` 125,360 plain, 92,896 with it). Why is not known. Time the
Linux app both ways before shipping it so.

**Real crashes turned back into lines**, both back ends, both versions:

| | Result |
|---|---|
| Program: index past the end, bad pointer | 4 of 4 per version: function and line of the crash and of its caller, from the stripped binary and the symbol file |
| Mac library in a C host: bad pointer | 0.0.25: all 3 frames with lines. 0.0.23: the export by name only |
| Mac library: index past the end | returns to the host; message names `mac.crash.read_past_end at mac/crash.blood:7` |
| Broken inputs (the other back end's symbol file; a plain build as symbol file) | refused or wrong, 2 of 2 per version |
| Core dump of a crashed program | as built: 1 file, 397,312 bytes. With `PR_SET_DUMPABLE 0`: none |

## Commands

```sh
export BLOOD_STD_STORE=$V/std-store                    # V: the compiler's folder
$V/blood build PKG --release --symbols -o app.sym      # BLOOD_RELEASE_CC=clang for clang
llvm-objcopy --only-keep-debug app.sym app.debug
llvm-objcopy --strip-all app.sym app                   # ship this
llvm-symbolizer --obj=app.debug --inlines 0xOFFSET
python3 checks/crash/symbolize.py app.debug app crash.txt   # today's text: finds the load base itself

sh checks/crash/check-exe.sh $V $OUT                   # resolved: 4 of 4; broken: 2 of 2
sh mac/blood-ffi/build.sh --with checks/crash/mac-with -o $B
sh checks/crash/mac-variants.sh $V $B                  # six builds
sh checks/crash/check-mac.sh $B                        # sizes; resolved: 4 of 4
python3 checks/crash/no-lines.py $B/own.sym.so.debug
sh checks/crash/check-core.sh $OUT/own.ship $OUT/core
```

(With 0.0.25 or 0.0.23 set `VB_BLOOD` for `build.sh`.)

## Design

### (a) Symbol files, per release

- Every release build: `--symbols`, then strip; never the unstripped file in a package.
- Keep, keyed by build id: ELF `<build-id>.debug`; Apple the dSYM (its UUIDs); Windows, until there is a PDB, the
  linker's map and the unstripped binary. Kept as release assets; never rebuilt later in the hope of equal bytes.
- The release job crashes a test build and resolves it, or fails.
- Our own links need `-Wl,--build-id=sha1`. `scripts/build-desktop.sh` links with `zig cc -s` today: no symbols kept.

### (b) The stores' channels

From documentation as I know it; **none checked here**.

| Channel | Gives | Needs from us |
|---|---|---|
| Apple crash logs (Xcode Organizer) | store and TestFlight users who share with developers | upload symbols with the build; keep the dSYM |
| MetricKit | stacks as binary UUID and offset, handed to the app at a later launch | a few lines of Swift; feeds (c) with no handler of ours. What it holds goes through (c)'s filter |
| Play Android vitals | native stacks from tombstones | `native-debug-symbols.zip`, or symbols in the bundle; a build id |
| Windows Error Reporting | crash buckets and dumps in Partner Center | a signed program, an account, a PDB (the compiler writes none) |
| Linux | nothing | |

### (c) Our own report

One record, a text the person can read whole:

```
vulti-crash 1
build <build id>    version <x.y.z>    target <triple>
what  signal 11            | trap bounds_check in <function> at <file>:<line>
at    +0x10b730 +0x10b78e +0x10ba44
```

- **Only these.** No fault address, registers, memory, values, messages, thread names, paths, host or user names,
  clock. An address is written only as an offset inside our own code; a word outside it is dropped. The trap line is
  built from constants in the binary; the values after the second `:` of today's message are cut off.
- Written by the handler with `write` alone, into one file (0600) opened at start. No allocation.
- Kept on the device. Next start: shown whole, "send" and "delete". Sent only on yes, exactly what was shown.
- It still says what the app was doing when it died. The person sees that before deciding.
- **Where to send it is the owner's question.** None proposed.

How, per kind:

| | Now | Needs |
|---|---|---|
| Library trap (Mac, Android) | the host reads code and message, writes the record | cut the values; no stack (wish 02) |
| Library signal | the host's handler, as `checks/crash/host.c` (walks frame pointers; x86-64 only, a test) | arm64 version; Apple may use MetricKit instead |
| Program (Linux, Windows) signal | our `sigaction` after the runtime's, replacing it | a `signal_safe` handler; not written |
| Program trap | **cannot be caught**: the runtime prints and exits | a fork change (wish 02), recommended |

Until the Linux app has this, its stderr (the journal) gets fault addresses and trap values.

### (d) System dumps

| | Switch off | What cannot be |
|---|---|---|
| Linux | `prctl(PR_SET_DUMPABLE, 0)` first thing in every process that holds vault data (measured above). Not `RLIMIT_CORE`: a piped `core_pattern` ignores it | root; swap, hibernation |
| Android | the same call, and no heap dumps | the system's tombstone for a native crash holds registers and memory near them, and its crash helper makes the process dumpable for it (**to check on a device**). Only a handler that exits without passing the signal on would avoid it, and then Play sees nothing: owner |
| Windows | exclude memory (`WerRegisterExcludedMemoryBlock`, `WerSetFlags` no-heap) and end the process in our exception filter before WER | an administrator can force full local dumps; thread stacks in a minidump. **Not tried** |
| macOS, iOS | `RLIMIT_CORE` 0 (off by default); hardened runtime, no `get-task-allow` | **the system's crash log, with the crashed thread's registers** |

What the last means: no heap or stack memory is in an Apple log, but about 30 registers are, so a crash inside a
cipher or key derivation can put some hundred bytes of key material or password into a file on the device, and, if the
person shares analytics, at Apple and in our Organizer. We cannot strip it. `@scrub` wipes registers on return, not at
a crash. What helps: code holding secrets has no trap it can reach, which is what the tests of the primitives are for.

## Compiler gaps

Drafts in `upstream/`; nothing posted: load base and build id in the report (01), a crash hook with addresses only (02),
names out of the binary yet kept in symbols (03), PDB (04), build id without `--symbols` and `--symbols` changing code (05).

## For the owner

1. Where a report goes, if anywhere.
2. Android: keep Play's native crash reports (tombstones hold memory), or suppress them.

## Downloads

Upstream's `blood-0.0.23-linux-x86_64.tar.gz` from its GitHub release, SHA-256
`22bc7b4896607dfc0d69dab91db54416b94367b81646e77d12054f682866ec9a`, as the seed. Read-only clones of `vultisig/blood`
and `vultisig/vulti`.
