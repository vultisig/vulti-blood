# Mac and iPhone: no crash file (decision 63)

2026-12-31. **Mended in source, not built or run on Apple**: the ledger's Mac and iPhone dump cells need a Mac before they read mended.

`mac/ui-shell/no_dumps_apple.c`, a constructor: SEGV, BUS, ILL, FPE, TRAP, ABRT end the process by `_exit`, on the main thread's own spare stack; no core; Blood's own handlers kept out (`BLOOD_BACKTRACE=0`) or replaced; on the Mac, standard error to nowhere when it is no terminal.

| Where | By |
|---|---|
| Mac app, the program that ships (not the tests' driver one) | `keys/no_driver.c` includes it; both `same.py` allow its two functions |
| Mac helpers | `mac/ui-shell/helpers.sh` |
| Mac extensions | `mac/ext/plugins.sh` |
| iPhone app | `ios/ui_shell/build.sh` |
| iPhone extensions | `ios/ext/build.sh`, in VultiFill.framework, which each loads |

**Run, Linux x86-64 only** (the same C in a Blood program, upstream-fork 0.0.25, both back ends, before and after the runtime's constructor; a marked secret, three crashes): as built prints values and dumps core; with the file 0 of 12 printed a byte or left a core. `checks/ui-driver/test.sh` and `same-test.py` pass. Not run: the pinned 0.0.27 (read: it still honours `BLOOD_BACKTRACE=0`). `.ips` suppression itself was proven by `handoff/ios/crash-1.md` with handlers of the same shape.

Not covered: a stack overflow off the main thread (still an `.ips`; in crash-1 it held no marker); memory or watchdog kills; the watch apps; an exception's reason or a `fatalError` text in the system log.

## For the Mac queue

1. Build the app as for a test install, the helpers, the extensions, and the iPhone app: all compile and link, `app.sh --driver` still says every function is the same.
2. In a build with a deliberate bad pointer, a `fatalError` and a Blood trap (made-up vault): no new `.ips` in `~/Library/Logs/DiagnosticReports` (Mac, simulator) or under Settings, Analytics (iPhone); no dialog.
3. A crash in AutoFill: the same.
