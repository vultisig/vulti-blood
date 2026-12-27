# A crash leaves nothing; we can still read ours

2026-12-27, decision 63: no crash reports, sent or written. Nothing ships; no cryptographer has reviewed this.
**Run on Linux x86-64 only**: nothing on a Mac, iPhone, Windows, Android or arm64. Fork compilers `vulti/all-0.0.23`
ee537182 (`8b9dd3da…`) and `vulti/all-0.0.25` f81cf33e (`90155066…`).

**Today the Blood apps do nothing about this**: no code switches dumps or crash printing off. The list below is what
each needs; no patch is written.

## Released app (`vultisig/vulti` 3f6bfc16)

No crash reporting SDK, nothing sent (its privacy page). Android keeps native symbol tables for Play; Apple release
builds make a dSYM. About system dumps: sent to the coordinating session by message.

## What a Blood binary does at a crash, as built

| | Program (Linux, Windows app) | Library (Mac, Android) |
|---|---|---|
| Trap (bounds, overflow) | prints kind, function, file:line, **values**, backtrace; exit 101; no core | nothing printed (seen, with a C host); the call returns 0 and the message, **values included**, is the host's |
| SIGSEGV and the like | prints **fault address** and backtrace, re-raises: **the system may dump core** | no handler; the system's default |

### A marked secret at a deliberate crash (`check-secret.py`, both back ends, both versions)

| Crash | As built | Hardened |
|---|---|---|
| index made from a secret byte | printed: `index 200 out of bounds` | 0 bytes printed |
| pointer made from 5 secret bytes | printed: `addr=0x…` = the bytes; core holds the stack and heap secret | 0 bytes, no core |
| pointer holding no secret | core holds the stack and heap secret | 0 bytes, no core |

The 32 bytes were never printed whole. Hardened runs that left anything: **0 of 6**, per version.

## Switching it off

Three calls first in `main`, or at the library host's start (`checks/crash/secret/harden.c`):

1. `prctl(PR_SET_DUMPABLE, 0)`: no core. `RLIMIT_CORE` is not enough: a piped `core_pattern` ignores it.
2. stderr to `/dev/null` (release builds): the runtime writes traps there and nothing can filter them.
3. An own `sigaction` for SEGV, BUS, ILL, FPE, TRAP, ABRT that only calls `_exit`, installed after the runtime's.

| Platform | Do | Left over, or unproven |
|---|---|---|
| Linux | 1, 2, 3 (run). Also the helpers that hold vault data | root; swap and hibernation |
| Android | 1; 3 without passing the signal on; a Java uncaught-exception handler that exits without calling the default | **not tried.** Without 3 the system writes a tombstone with registers and memory near them, `dumpable` or not (from knowledge) |
| Windows | the runtime's filter already ends the process itself, so WER should not see a program's crash (read in the source); no per-exe exclusion (`switch-off.md`) | **not run.** An administrator can force local dumps |
| macOS, iOS | `RLIMIT_CORE` 0; hardened runtime, no `get-task-allow`; 3 | **needs a Mac**, below |

**Apple.** The system writes a crash log by itself when a signal ends a process: all threads' stacks as addresses and
the crashed thread's registers, no heap or stack memory. About 30 registers can hold some hundred bytes of a key or
password. The user's analytics setting decides only whether it is sent; there is no switch for the app. A handler that
exits instead of re-raising is, to my knowledge, how to get no log, **unverified**. To check on a Mac and an iPhone: a
test build with 3, crash it by a bad pointer and by a Swift `fatalError`, look for a new `.ips`.

**Also.** The Mac Swift layer drops the trap message before `fatalError` (`Core.swift` `kind`), which is right.
`VBTrap.description` still includes it: anything that prints the error value puts it in Apple's log. Drop it there.
The stores get nothing from us: no symbols uploaded (Apple's export option off; none in the Android bundle).

## Symbol files, for our testing

Build with `--symbols`, strip, keep the file under the build id. On 0.0.23 the exports get no lines: use 0.0.25.
Windows gets no debug info (no PDB). Apple objects carry DWARF (objects only were built: no dSYM made).

The Mac library (332 exports and a test one) linked whole into a Linux `.so`, stripped, bytes:

| | plain | `--symbols` | `--strip-blame` |
|---|---|---|---|
| 0.0.23 own | 5,526,808 | 5,783,768 | 5,035,400 |
| 0.0.23 clang | 5,557,464 | 5,814,680 | 5,063,432 |
| 0.0.25 own | 5,467,552 | 5,724,704 | 5,122,440 |
| 0.0.25 clang | 5,489,056 | 5,746,144 | 5,141,256 |

- `--symbols` adds 257 kB, mostly unwind tables; `.text` keeps its size. Symbol file 19 to 20 MB. Speed not timed.
- A small program's code **does** change with `--symbols` (0.0.23 `.text` 125,360 plain, 92,896 with): time the Linux
  app before shipping it that way.
- Real crashes, per version, both back ends: program 4 of 4 and library 4 of 4 resolved to function and line from
  stripped binary plus symbol file; wrong symbol files refused, 2 of 2.

**Can the crash table leave the shipped binary? Yes**, with `--strip-blame`: 345 to 491 kB less. Then a trap says
`in ?` (nothing locates a library trap), and it cannot be combined with `--symbols`; the unstripped link of the same
build still names a bad pointer's functions (2 of 2), without lines. The values stay in the message either way.
**Recommended: keep it** until the compiler can do both (wish 03), so that what we test is what ships.

## Commands

```sh
export BLOOD_STD_STORE=$V/std-store                    # V: the compiler's folder
$V/blood build PKG --release --symbols -o app.sym      # BLOOD_RELEASE_CC=clang for clang
llvm-objcopy --only-keep-debug app.sym app.debug
llvm-objcopy --strip-all app.sym app
python3 checks/crash/symbolize.py app.debug app crash.txt

python3 -I checks/crash/check-secret.py $V $OUT        # hardened runs that left something: 0 of 6
sh checks/crash/check-exe.sh $V $OUT                   # resolved: 4 of 4; broken: 2 of 2
VB_BLOOD=0.0.25 sh mac/blood-ffi/build.sh --with checks/crash/mac-with -o $B
sh checks/crash/mac-variants.sh $V $B && sh checks/crash/check-mac.sh $B
python3 checks/crash/no-lines.py $B/own.sym.so.debug   # functions without a line
```

## Compiler wishes

`upstream/`, nothing posted: load base in the backtrace (01), a build switch that prints nothing at a trap (02),
`--strip-blame` with `--symbols` (03), PDB (04), build id always and unchanged code under `--symbols` (05).

## Downloads

Upstream's `blood-0.0.23-linux-x86_64.tar.gz` from its GitHub release, SHA-256
`22bc7b4896607dfc0d69dab91db54416b94367b81646e77d12054f682866ec9a`, as the seed. Read-only clones of `vultisig/blood`
and `vultisig/vulti`.
