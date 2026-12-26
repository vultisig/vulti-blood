# The system probe on a Mac (`system.md`, steps 1 to 4)

2026-12-26, 21:27 to 21:33 +04, the Mac session. Apple silicon, macOS 26.6
(25G72), Apple clang 21.0.0 (clang-2100.4.1.1). Toolkit: vultisig/blood
`vulti/ui-system` at `80031b8f`, a new worktree. Blood: upstream v0.0.23
(`f3fc22cb`) built from source on this Mac, `blood 0.0.23 (#219fa5d2,
store vintage #ce5d0f30)`; not upstream's released binary. One run of each
step, load 5 to 7 (other work on the Mac). Step 5 (with a person) not run.

## Outcome

- **Apple's compiler refuses `shell_mac.m` as written: 25 errors, all in
  `pkg/ui/mac/system_mac.inc`, of two kinds.** Three changed lines mend
  them (below); then it prints nothing.
- **Tests: 37 of 37 and 77 of 77 pass.**
- **`sysprobe check`: `24 ok, 0 failed`, exit 0**, first run.
- **Links and a file opened by the system reach it:** x=1 (started by the
  link), x=2 and the file (already running).
- **Memory: the footprint is 232 MB standing still and reached 367 MB once,
  in the first phase that ticks once a second.** It did not rise in the
  same phase at 1400x900. Most of it is one vmmap line, "owned unmapped
  (graphics)", 184 MB.
- **`build.sh` built the probe from the unmended source** (it takes
  `git archive HEAD`), so Blood's own build of the Objective-C does not use
  `-Werror`: check and memory ran on `80031b8f` as it is.

## 1. The compiler

`xcrun clang -std=c23 -fobjc-arc -Wall -Wextra -Werror -fsyntax-only pkg/ui/mac/shell_mac.m`
(with `-ferror-limit=0` to see all): full text in `system-mac/clang-1.txt`.

| Count | Kind | Where |
|---:|---|---|
| 1 | `-Wdeprecated-declarations`: `validateMenuItem:` "is now a method of the NSMenuItemValidation protocol" | `system_mac.inc:155` |
| 24 | `-Wnullability-completeness`: "pointer is missing a nullability type specifier" | `system_mac.inc`, lines 11 to 460 |

The 24 come from two `_Nullable` at lines 426 and 460: once one pointer in
a file is marked, clang wants all of them marked.

The mend, `system-mac/system_mac.diff`, three lines:

```diff
-@interface UiSysMenuTarget : NSObject
+@interface UiSysMenuTarget : NSObject <NSMenuItemValidation>
-typedef void (^UiSysWritten)(NSError *_Nullable);
+typedef void (^UiSysWritten)(NSError *);
-          completionHandler:(void (^)(NSError *_Nullable))written {
+          completionHandler:(void (^)(NSError *))written {
```

It is the smallest change that compiles, not a judgement on style: the
other way is to mark every pointer, or `NS_ASSUME_NONNULL_BEGIN`/`END`
round the file (not tried). The mend was type-checked only; the probe that
ran was built without it.

Tests, with the mend in the worktree:

| Command | Result |
|---|---|
| `blood test pkg/ui/mac_smoke_tests.blood pkg/ui/mac_shell_tests.blood` | `picked=37 executed=37 passed=37 failed=0` |
| `blood test pkg/ui/system_tests.blood pkg/ui/system_host_tests.blood pkg/ui/window_host_tests.blood pkg/ui/app` | `picked=77 executed=77 passed=77 failed=0` |

## 2. The probe, without a person

`mac/ui-probes/system/build.sh <worktree> <scratch>/out`: "ok: check",
"built". `sysprobe check`: `system-mac/check-1.txt`, last line
`24 ok, 0 failed`, exit 0. "status item" passed, so the private name still
holds on macOS 26.6.

Links, in a bundle `org.vulti.blood.sysprobe` (ad-hoc signed, in the
scratch folder, not `/tmp`):

```
note: start look dark=true
note: link sysprobe://pair?x=1
note: link sysprobe://pair?x=2
note: file /private/etc/hosts
```

The file arrives as `/private/etc/hosts`, not `/etc/hosts` as `system.md`
expects: the system resolves the link. Ended by its pid (not Cmd+Q), taken
out of Launch Services, bundle deleted.

## 3. Size

`sysprobe` as built with `--release`: 1,676,405 bytes. After `strip -x`:
1,676,437 (32 more: there was nothing left to strip).

## 4. Memory

`sysprobe memory`, 58 s by its own clock (launch 21:29:11, vmmap 21:30:09),
then the last lines. Whole output: `system-mac/memory-1.txt`. The window
was on screen; nobody was asked not to touch the Mac beyond a line in chat.

| Phase | Footprint, MB | Metal, MB | One drawable, MB |
|---|---:|---:|---:|
| still, 700x560 | 232.2 | 24.3 | 6.0 |
| 1 tick a second | **366.7** | 30.4 | 6.0 |
| 8 ticks a second | 239.5 | 30.9 | 6.0 |
| still again | 239.5 | 30.9 | 6.0 |
| still, 1400x900 | 255.5 | 44.8 | 19.2 |
| 1 tick a second, 1400x900 | 255.6 | 44.8 | 19.2 |
| still again, 1400x900 | 255.6 | 44.8 | 19.2 |
| Blood still, bare window 1/s | 305.2 | 83.9 | 19.2 |

vmmap, taken after "still, 1400x900": footprint 255.6M, **peak 367.5M**.
Dirty, the lines over 1 MB:

| Region | Dirty |
|---|---:|
| owned unmapped (graphics) | 184.3 M |
| IOSurface | 39.1 M |
| MALLOC_SMALL | 14.7 M (13.0 M allocated in the default zone) |
| owned unmapped | 5.1 M |
| IOAccelerator (graphics) | 3.9 M |
| `__DATA_DIRTY` | 1.8 M |

Against the table in `system.md`, as far as one run says:

- **Ticking was high once and the Metal column stayed low** (30 MB at
  367 MB): by the table, the window server's or Core Animation's surfaces,
  not the renderer's textures. But it was the first ticking phase only:
  8 ticks a second, and 1 tick a second at the larger size, did not rise.
  So it may be a one-time cost of the first frames after standing still,
  not of ticking as such. One run cannot tell.
- **The bare window line rose by 50 MB**, and Metal with it (44.8 to 83.9).
- **Size:** 700x560 to 1400x900 added 23 MB of footprint and 20.5 MB of
  Metal; one drawable grew by 13.2 MB. That is fewer than two drawables.
- **Standing still is already 232 MB**, against "some 60 MB" computed from
  the source. 184 MB of it is "owned unmapped (graphics)", which is none
  of the renderer's listed textures by name.

## Not run

Step 5, all eight points (a person, System Settings, VoiceOver). A second
memory run, a quiet machine, `check-stub.sh`, the tests at `0236ff9a` (none
failed here, so not needed), the released Blood binary.

## Left on the Mac

Worktree `/Users/dev/Dev/Vulti/blood-fork-wt/ui-system` with the three
mended lines uncommitted; the probe in the scratch folder (temporary). No
process, no Launch Services entry, no bundle.
