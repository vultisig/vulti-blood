# Switching it off, per platform

For the platform sessions. Decision 63: nothing of the vault in a dump or crash file; no report. Measurements: `plan.md`.
**Run** = tried on Linux x86-64 here. Everything else is **not tried**: read in the source or known, and yours to prove
with a test build that crashes on purpose with a marked secret in memory.

## Every platform

- [ ] In every process that holds vault data (the app, helpers, AutoFill, browser relay, agent tools), first thing,
      before any secret is read. `exec` undoes it (**run**): each program calls for itself.
- [ ] No value in a message: never a secret, or anything made from one, in an `assert` text, `fatalError`, exception or log.
- [ ] A host never logs or interpolates `blood_last_trap_msg`; pass on the code only (`android/bindings/vu.c` does).
      `VBTrap.description` includes the
      message: cut it.
- [ ] Release builds only; debug builds keep their traces.

## Linux

All **run** from Blood itself, `checks/crash/off/exe/main.blood` (copy `switch_off`): 6 of 6 crashes, both back ends,
0.0.23 and 0.0.25, printed 0 bytes and left no core. Manifest: `ffi.symbols: ["prctl", "open", "dup2", "signal", "dlsym"]`.

- [ ] `prctl(PR_SET_DUMPABLE /*4*/, 0, 0, 0, 0)`: no core, also with a piped `core_pattern` (kernel rule, not run).
- [ ] stderr to `/dev/null`: the runtime prints traps there, with values, and nothing filters them.
- [ ] `signal(n, address of libc _exit)` for 4, 5, 6, 7, 8, 11: replaces the runtime's handler; exit status is `n`.
      (A stack overflow cannot run it and ends by the default action; no core because of the first line.)
- [ ] `RLIMIT_CORE` 0 is not needed. It stopped a plain core file (**run**) but a pipe handler ignores it.

What changes with dumpable 0 (**run**, `linux-limits.c`, as an ordinary user): a process of the same user can no longer
read its memory or attach, **nor read `/proc/<pid>/exe`**.
- [ ] A peer check that reads that link (the browser relay) fails: verify first, set dumpable 0 after, before any secret.
- [ ] Try the file chooser and other desktop portals: they read `/proc/<pid>` of the caller (known, not tried).

Cannot: root; the kernel's own dump; swap and hibernation images hold whatever was in memory.

## Android (not tried)

- [ ] `prctl(PR_SET_DUMPABLE, 0)` when the native library loads.
- [ ] Native handlers for SEGV, BUS, ILL, FPE, TRAP, ABRT that call `_exit` and **do not pass the signal on**:
      otherwise the system writes a tombstone (registers and memory near them), and it makes the process dumpable to do so.
      Install after ART and every library has installed theirs; check no tombstone appears (`adb bugreport`, logcat).
- [ ] Java/Kotlin: `Thread.setDefaultUncaughtExceptionHandler` that ends the process without calling the previous one.
- [ ] `android:debuggable` false; no heap dump written by our code.

Cannot: an exception message or stack already logged; root; what the system dumps for a hang (ANR: stacks, no memory).

## Windows (not run; Wine has no error reporting to test against)

- [ ] At start: `SetErrorMode(SEM_FAILCRITICALERRORS | SEM_NOGPFAULTERRORBOX)`;
      `WerSetFlags(WER_FAULT_REPORTING_FLAG_NOHEAP)`; `_set_abort_behavior` so that `abort` asks for no report.
- [ ] **Not** `WerAddExcludedApplication` while another app has the same exe name (the released one does): it is keyed
      by the name alone, stays set, and would switch off that app's reports too.
- [ ] `SetUnhandledExceptionFilter` with a filter that calls `TerminateProcess`, set after the runtime's (which already
      does so for a program: read in the source).
- [ ] stderr to `NUL`.
- [ ] Secrets held long: `WerRegisterExcludedMemoryBlock` on their blocks.
- [ ] No `/GS` or CRT `abort` path in our C that fast-fails past the filter.

Cannot: an administrator's `LocalDumps` setting (full memory dumps); a system crash dump and the hibernation file hold
memory; a fast-fail never reaches the filter, and without the exclusion it can still be reported.

## macOS, iOS (not tried)

- [ ] `setrlimit(RLIMIT_CORE, {0, 0})`.
- [ ] Release signed without `com.apple.security.get-task-allow`; hardened runtime on the Mac.
- [ ] `sigaction` for SEGV, BUS, ILL, FPE, TRAP, ABRT to a handler that only calls `_exit`, so that the system writes no
      crash log. **Unproven**: check that no `.ips` appears, for a bad pointer and for a Swift `fatalError`.
- [ ] `NSSetUncaughtExceptionHandler` that calls `_exit` (an exception's reason goes into the log).
- [ ] stderr to `/dev/null`.
- [ ] No symbols uploaded to Apple (export option off).

Cannot, if a log is written after all: every thread's stack as addresses and **the crashed thread's registers**, up to
some hundred bytes of a key or password; no heap or stack memory. It stays on the device; it goes to Apple if the user
shares analytics. There is no app setting against it.

## Watch

- [ ] Apple Watch: the Apple list (not tried; the log reaches the paired iPhone).
- [ ] Wear OS: the Android list.
