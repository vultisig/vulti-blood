Title: `blood_ui_watch_fd` on Windows

**Problem**
`Shell.fd` wakes a window when a file is ready, on macOS and Linux. On Windows `blood_ui_watch_fd` returns 0, so a program with work on another thread has to look again and again. dev 589866c1 is the same.

**Proposed behavior**
On Windows the number is a waitable kernel handle, such as an event (64-bit Windows keeps the significant part of one in 32 bits). One-shot, level-triggered and rearmed as on the other systems; the system's thread pool waits.

**Alternatives**
Sockets by `WSAEventSelect`, which can stand on top of this. A version with tests in `smoke_shell_win.c` is on our branch `vulti/ui-windows`; under Wine 9 an event set at 150 ms is heard at 152 ms. Not yet run on Windows.
