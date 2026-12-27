# Does a crash leave anything? (crash-1, queue entry 5) — DRAFT

2026-12-27. Mac (arm64), Xcode 27.2, iPhoneSimulator 27.2 SDK, compiler `blood-out/all-0.0.23/blood` (read only). A simulator of
my own, "BloodIOS-crash" (iPhone 17, iOS 27.2), headless. EXPERIMENT: a fake 32-character marker stood in for a secret; no real
secret, vault, keychain or the released app was read or touched. Nothing committed. The Blood **Mac app was not built or crashed**
(see "Not done"). Sources and tables: `crash-1/`.

## In short

1. **Handlers that only `_exit` leave no crash file. Proven**, on macOS and in the iOS simulator, for SEGV, BUS, ILL, FPE, TRAP
   and ABRT, for Swift's `fatalError`, a failed Swift bounds check and a nil unwrap, for an uncaught Objective-C exception, and in
   the simulator app itself (bad pointer in Objective-C, bad pointer inside Blood code, trap, abort, exception, `fatalError`):
   **0 of 30** handled crashes left an `.ips` within 30 s, no ReportCrash file, no Mac dialog. One exception: a **stack overflow**
   still left a file unless the handlers run on an alternate stack (`sigaltstack` + `SA_ONSTACK`); with that, none.
2. **As built, every crash leaves an `.ips`, and the marker is in it** when the secret's bytes are in registers: FOUND in 22 of
   the 36 as-built files, always as the registers' values written as decimal numbers (little-endian 8-byte words), never as text.
   No stack or heap memory is in the file: the stack and heap copies were NOT FOUND in any of them.
3. **The unified log is a second place.** An uncaught exception's reason and a `fatalError` message are written to the system
   log by the process itself (CoreFoundation, libswiftCore) *before* any handler runs: the marker was FOUND there even with the
   `_exit` handlers, even with `NSSetUncaughtExceptionHandler`, even with stderr on `/dev/null`. Only "no value in a message"
   stops that. The `.ips` itself did not carry these messages (ReportCrash calls them "sensitive" and leaves them out, but logs them).
4. **A crash of the app inside the simulator raises macOS's own crash dialog** on the Mac's screen ("vbct-app quit unexpectedly
   … send a report to Apple"). I did not expect this and it broke the brief's rule; details below. I stopped on the coordinator's word.
5. **Blood's runtime, linked as a library in the app, installs no signal handler** (all six were the system's default at launch
   and after the first screens were drawn) and prints nothing at a trap. A Blood trap does not end the app: the call returns 0
   and `blood_last_trap_msg` holds a text **with the number made from the marked byte in it** (FOUND). It reaches a log only if
   the host prints it.

## The table

"Report" = a new file named after the test process under `~/Library/Logs/DiagnosticReports`, looked for until 30 s after the
crash. Marker = `find.py` over the file: the 32 characters, their first and last 8, hex, base64, and each 8-byte word as decimal
and hex in both byte orders. Each case ran once. Whole rows: `crash-1/results-*.csv`.

### A. Plain processes (macOS command line; iOS simulator by `simctl spawn`): the two gave the same answer in every row

| Crash | As built: report | marker in it | With `_exit` handlers: report |
|---|---|---|---|
| bad pointer (SEGV, unmapped address) | yes | **FOUND**: x19..x22 (where the test put it), also x8, x10..x12 | **no** |
| write to a read-only page (BUS) | yes | **FOUND**, same registers | **no** |
| undefined instruction (ILL) | yes | **FOUND**, same | **no** |
| `brk #1` (TRAP; what `__builtin_trap` makes) | yes | **FOUND**, same | **no** |
| `raise(SIGFPE)` (FPE; arm64 has no trapping integer division) | yes | **FOUND**: x22, x10..x12 | **no** |
| floating-point trap enabled, 1.0/0 (arrives as **SIGILL**, not FPE) | yes | **FOUND**, x19..x22 and others | **no** |
| `abort()` (ABRT) | yes | **FOUND**: x22 only | **no** |
| stack overflow (SEGV on the guard page) | yes | NOT FOUND | **yes** (handler cannot run); with `sigaltstack`: **no** |
| uncaught NSException, marker in the reason | yes | NOT FOUND in the file (but see the log) | **no** (also no with `NSSetUncaughtExceptionHandler` → `_exit` alone) |
| Swift `fatalError`, fixed message | yes | NOT FOUND | **no** |
| Swift `fatalError`, marker in the message | yes | NOT FOUND in the file (but see the log) | **no** |
| Swift index out of range; nil unwrap | yes, yes | NOT FOUND | **no**, **no** |
| bad pointer after `setrlimit(RLIMIT_CORE, 0)` | yes | **FOUND** | not run |

The Swift rows are NOT FOUND because that small program never had the bytes in registers at the trap; it is not a property of
Swift. The exit status with handlers is the signal's number (11, 10, 4, 5, 8, 6): the handler ran.

### B. The simulator app (test build `org.vulti.blood.crashtest`, executable `vbct-app`)

The app was started, drew its first screen (checked by one picture), and 6 s after becoming active the hook put the marker on
the C heap, on Blood's heap (a `Vec<u8>` made by a test export), on the stack and in x19..x22, and crashed.

| Crash | As built: report | marker in it | Mac dialog | With handlers at launch: report | Mac dialog |
|---|---|---|---|---|---|
| bad pointer, Objective-C | yes | **FOUND** (x19..x22, x6, x9..x11, x28) | **yes** | **no** | no |
| `brk #1` | yes | **FOUND** (same) | **yes** | **no** | no |
| `abort()` | yes | **FOUND** (x6, x22, x28) | **yes** | **no** | no |
| uncaught NSException, fixed reason | yes | **FOUND** (x28) | **yes** | **no** | no |
| Swift `fatalError("crash test")` | yes | **FOUND** (x19..x22, x28) | **yes** | **no** | no |
| bad pointer read **inside Blood** (`std.ffi.Ptr.from_raw(..).read()`) | yes | **FOUND** (x6, x28) | **yes** | **no** | no |
| Blood trap (index from a marked byte, out of bounds) | no crash: the call returned 0, trap code 4, the app ran on | message: **FOUND** (the number) | no | not run | |

- Swift: the simulator build links no Swift today. A two-line Swift file with `fatalError` was added to the test build; it linked
  at once (`libswiftCore.dylib` from the system).
- x28 and x6 holding marker words in rows where the test did not put them there (exception, abort, Blood) is the point: a
  register keeps what an earlier copy left in it.
- The app's own stderr and the simulator's and the Mac's unified log for these runs: marker NOT FOUND (the messages were fixed).
- "Mac dialog: no" for the handler rows is from the Mac's log (no ReportCrash report, UserNotificationCenter not started), not
  from looking at the screen.

## Finding: the Mac's crash dialog (my fault; stopped)

A crash of an **app bundle** in a headless simulator is handled by the Mac's ReportCrash like a Mac app's: it wrote the `.ips`
to the Mac's `~/Library/Logs/DiagnosticReports` and started `UserNotificationCenter`, which put up "vbct-app quit unexpectedly.
Click Report to see more detailed information and send a report to Apple." The Mac's log shows it started **6 times**, once per
as-built app case, at 22:45:03 (bad pointer), 22:45:52 (trap), 22:46:38 (abort), 22:47:24 (exception), 22:48:09 (`fatalError`),
22:48:55 (bad pointer in Blood). Whether six dialogs stood or one replaced another I cannot say: I did not look at the screen.
Each of those six `.ips` held the marker (FOUND, registers, table B). The dialog offers to send the report to Apple; nothing was
sent by me. I did not dismiss it, changed no CrashReporter setting and ran no further app case once told (all six as-built
cases had already run; the handler cases raised none). The 60 plain-process crashes (macOS and `simctl spawn`) raised none:
in their time windows the log has no start of `UserNotificationCenter`.

For the owner's question this is also an answer: **as built, a crash of the iPhone app shows the user a prompt to send Apple a
file that holds register contents**, and in the simulator that prompt is the Mac's.

## What an `.ips` holds (as built)

Two JSON parts, 7.6 kB for a plain process, 21.6 kB for the app. Header: app name, version, bundle id, OS version, a
timestamp, an incident id. Body: process name and **path** (the app's holds the user's home folder), pid, parent, user id, a
per-device `crashReporterKey`, hardware model, OS build, code-signing fields, the exception (type, signal, **faulting
address**), the termination reason, **every thread** with its frames (image index, offset, symbol where known: the test's own
function names were there) and **every thread's registers** (x0..x28, fp, lr, sp, pc, cpsr, far, esr: 6 threads in the app,
not only the crashed one as `switch-off.md` says), 42 bytes of **code** before and at the pc, the loaded images (name, path,
UUID, base, size), a summary of memory regions (sizes, no contents) and the region of the faulting address. **No stack words,
no heap, no memory contents.** `asi` (the abort line) only for `abort()` on macOS; exception reasons and `fatalError` messages
are not in the file. So the exposure is: 29+ registers of each thread, up to 8 bytes each, plus the faulting address (a
pointer made from secret bytes would be printed, as on Linux).

Where: both the Mac's processes and the simulator's (spawned process and app) write to the **Mac's**
`~/Library/Logs/DiagnosticReports`. The simulator's own `data/Library/Logs/CrashReporter` (a link into
`~/Library/Logs/CoreSimulator/<udid>/`) got nothing, and its `system.log` and `asl` files did not hold the marker. A real
iPhone will differ (the file stays on the phone, Settings › Analytics): not tried.

## The unified log

`log show` over each run's window, searched the same way (`logfind.py`).

| Run | marker lines | from |
|---|---|---|
| macOS processes | **9** | 4 CoreFoundation "Terminating app due to uncaught exception … reason" (one per exception case: as built, with handlers, with the exception handler, with stderr on `/dev/null`); 2 libswiftCore "Fatal error: …" (as built and with handlers); 3 ReportCrash "ASI found … (sensitive)" for the three of these that got a report |
| simulator processes | **6** in the simulator's log (same 4 + 2), **3** in the Mac's log (ReportCrash) | |
| simulator app | 0 | messages were fixed text |

All at level Default, which is kept on disk. Registers, stack and heap never appeared in the log. The same text also went to
stderr (FOUND there in every exception and `fatalmsg` case, except with stderr on `/dev/null`).

## Core files

`ulimit -c` is 0 by default; `kern.coredump` is 1 and the pattern `/cores/core.%P`, but `/cores` belongs to root (755). With
`ulimit -c unlimited` a bad-pointer crash left **no** core (`/cores` stayed empty) and an `.ips` as usual. So on this Mac a
core needs root's help; `RLIMIT_CORE` 0 costs nothing and was run, but **it does not stop the `.ips`** (table A, last row).

## Blood's runtime in the app

- Signal handlers: none. At launch and at the crash all six signals had the default action and no alternate stack was set.
  The archive imports `raise`, `sigprocmask`, `_exit`, `write`, `dprintf`; not `sigaction`, `signal`, `sigaltstack` or `backtrace`.
- A trap (bounds check): nothing on stderr, nothing in the log, no crash. `blood_last_trap_code` 4, and the message, 108 bytes:
  `trap: bounds_check in vulti_app:app.<function> at app/main.blood:<line>: index NNN out of bounds for len 4`, NNN being the
  number made from the marked byte. Function, file, line and **value**: the host must never print or log it (the iOS shell's
  `view.failed` goes to `NSLog`: I did not check what text reaches it).
- A bad pointer inside Blood: an ordinary SIGSEGV; as built an `.ips` with Blood's frames, with the handlers nothing.

## The switch-off checklist (`reports/crash/switch-off.md`)

| Item | Tried? | Result |
|---|---|---|
| **Every platform:** in every process, first thing, before any secret | partly | In the app: handlers set in a constructor before `main` were still ours at the crash; UIKit and Blood replaced none. Extensions (AutoFill) and helpers: not tried. `exec`: not tried here |
| No value in a message (`assert`, `fatalError`, exception, log) | **tried** | It matters more than the list says: the message goes to the unified log and stderr whatever handlers are set. Not in the `.ips` |
| Host never logs `blood_last_trap_msg` | **tried** (that it holds a value) | The message held the number made from the marked byte. Whether today's shell logs it: not checked |
| Release builds only | not tried | |
| **macOS, iOS:** `setrlimit(RLIMIT_CORE, {0,0})` | **tried** | Call succeeds; no core either way here (`/cores` not writable); does not stop the `.ips` |
| Signed without `get-task-allow`; hardened runtime | not tried | No identity used. The ad-hoc test app carries no entitlements |
| `sigaction` for the six → `_exit`, no `.ips` | **tried: proven** | 0 of 30 left a file (macOS 12, simulator process 12, app 6). Needs `sigaltstack` + `SA_ONSTACK` for a stack overflow: without it the file is written |
| `NSSetUncaughtExceptionHandler` → `_exit` | **tried** | No `.ips` (the ABRT handler alone also gives none). The reason is in the log and on stderr all the same |
| stderr to `/dev/null` | **tried** | stderr 0 bytes; the unified log still got the reason |
| No symbols uploaded | not tried | Nothing is exported here |
| "Cannot: the crashed thread's registers…" | corrected by this run | The file holds **every thread's** registers, and the faulting address |
| **Watch:** the Apple list | not tried | No watch build was crashed |

Not covered by handlers at all, and not tried: the system ending the app without a signal to it (memory pressure "jetsam",
watchdog `0x8badf00d`, `SIGKILL`), hang and "spin" reports, and a second Mach exception server. These write their own reports;
what they hold I did not see.

## What I did, exactly

- Plain processes: `crash-1/crashtest.m` (C/Objective-C, registers loaded by inline assembly just before the crash) and
  `crashswift.swift`; `run.py mac|sim` runs 31 cases each; `find.py`, `logfind.py` search without printing.
- The app: not `build.sh` (it runs git commands, and `ios/ui_shell` was being edited): a **copy of an earlier scratch
  simulator build** (its workspace and its compiled `BloodView.o`, `metal_mac.o`, `main.o`, `drive.o`, of 22:18 today), plus
  `entry-addition.blood` appended to the copy's `app/main.blood` (export `vulti_ios_crashtest`), the Blood archive rebuilt
  (27 s, `nice -n 15`), `crashhook.m` and `fatal.swift` linked in, bundle id and executable name changed, ad-hoc signed
  (`build-app.sh`). No cryptographic code changed; nothing in the repository's tree but this report.
- Files my tests made in `~/Library/Logs/DiagnosticReports`, all deleted at the end (40; the folder went 344 → 355, the other
  11 are not mine and were not opened): `vbct-try-segv-*.ips` (1), `vbm-core-p-*.ips` (1), `vbm-<kind>-<mode>-*.ips` (16:
  segv-p, segv-pc, bus-p, ill-p, trap-p, fpe-p, fpe2-p, abrt-p, stack-p, stack-h, exc-p, exc-pn, fatal-p, fatalmsg-p, oob-p,
  nil-p), `vbs-…` (the same 16), `vbct-app-2026-12-27-{224503,224551,224638,224724,224809,224855}.ips` (6).

## Not done, and what is weak

- **The Blood Mac app** part of entry 5: not built, launched or crashed, by instruction (a crash dialog would disturb the
  agent measuring pixels; this run shows it would indeed appear). Left to the first agent or a quiet moment. Table A's macOS
  command-line rows stand in for the mechanism; a windowed, hardened, sandboxed Mac app is not proven by them.
- No real device: iPhone, watch. The simulator's crash path is the Mac's ReportCrash; an iPhone's is its own.
- The app was crashed on its first screen, with **no vault open**: the planned run after `scripts/first.txt` (test vault open,
  searching the file for the test passphrase too) was not made, because of the dialog.
- "Blood trap, with handlers" was not run (it does not crash). Each case ran once.
- `report_after_s` in the two process CSVs is an upper bound (looking began after the last case was started); in the app CSV
  it is seconds from the process's end. All reports that came, came within 3 s.
- The handler in the tests is `_exit(signal number)`: nothing wipes memory first, and nothing was measured about what the
  system keeps of a process that exits this way beyond: no `.ips`, no ReportCrash line for it, no dialog.
- Slip: while searching the Mac's log for dialog lines, one of my own commands printed log lines carrying the fake marker
  into my working output. It is fake data and is in no file here; the marker file stays in scratch.
- "0 of 30" counts the cases with the plain handlers: 12 on macOS, 12 as simulator processes (8 C kinds and 4 Swift each),
  6 in the app. Not in it: the stack overflow (2 files without an alternate stack, none in 2 runs with one) and the
  exception-handler-only cases (2, no file). "36 as-built files": 15 per platform and 6 of the app.
