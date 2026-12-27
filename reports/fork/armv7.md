# 32-bit ARM Android: the patch in upstream's issue 8869, read

2026-12-27, for decision 65. The owner sent the patch: two commits of 26 December by an outside contributor, 41 files, about 180 lines. Read line by line; **nothing of it is in our fork yet, and nothing was built with it.** It holds compiler and std code only, nothing odd in it. It is not on upstream's dev (08cf1146).
The file itself is not kept here, for it names its author.

**It is a good beginning and saves us the plain part. As it stands I would not run the core on it: its calls to the system are wrong in at least four places.**

## What it brings

- The target `android-armv7` (`armv7-unknown-linux-android28`), its table rows, data layout, errno and system call numbers. The numbers I know agree.
- How C records are passed and returned by ARM's rules, one of the harder parts. No test comes with it.
- 32-bit forms of the C calls the runtime makes for memory (`mmap`, `munmap`, `mprotect`, `madvise`, `dlsym`, `dlerror`).
- `struct stat` and the clock's 32-bit `timespec`.

## What is wrong or missing

| | What | Seen by |
|---|---|---|
| 1 | **Calls through `syscall()`.** std passes 64-bit numbers there. On ARM each takes two registers, so the kernel gets every argument in the wrong place: waiting for a lock among them | reading; clang's code for both forms |
| 2 | **`epoll`'s event** is given 12 bytes, as on x86-64. ARM's has 16, the data at 8 | clang |
| 3 | **The crash trace** reads the registers at 0, 4 and 8. They lie at 76, 84 and 92 | clang |
| 4 | **The time limit of a lock's wait** is still written with 64-bit fields, and the kernel's old call reads 32-bit ones | reading |
| 5 | The processor is asked of the running system (`uname`), not known from the target. A 32-bit program on a 64-bit kernel may be told `aarch64` and then use arm64's numbers | reading; the same fault the Android session met under an emulator |
| 6 | No floating-point calling rule or processor is named to clang, `armeabi-v7a` is `softfp` with VFPv3-D16 | reading |
| 7 | 64-bit atomics: not looked at in the patch | |
| 8 | `@scrub`, the wipe at a trap and the constant-time marks have nothing for ARM. Ours to write | reading |
| 9 | No tests | |

It does not apply cleanly to our 0.0.25: three files conflict, all small.

## Order

1. After "whole": a branch `vulti/android-armv7` over 0.0.25, the patch's table rows and record rules, then the points above. 1, 2, 4 and 5 before any run.
2. The processor by the target (5) goes to the fork for all targets, for it mends the emulator's fault too.
3. The Wear OS session runs it under emulation. Only then figures for speed.

32-bit pointers beside a real system are the same work for Apple's `arm64_32`; there the registers are 64 bits wide, so points 1 and 4 look different.
