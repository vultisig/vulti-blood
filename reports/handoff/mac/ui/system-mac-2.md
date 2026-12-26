# The toolkit's system part again, and its memory (queue entries 19 and 14)

2026-12-26, 23:48 to 23:56 +04, the Mac session. Apple M5 Max, macOS 26.6, Apple clang 21.0.0. Toolkit: vultisig/blood
`vulti/ui-all` at `a867a941`, a new worktree, nothing mended in it. Blood: upstream v0.0.23 built from source here,
`blood 0.0.23 (#219fa5d2, store vintage #ce5d0f30)`. vulti-blood main at `68c6269a`. Built-in display, screen unlocked, nobody
at the keyboard, load 2.0 to 3.5. Two system dialogs lay on the screen throughout (see QUEUE.md, "Needs the owner").

## Outcome

- **Apple's compiler takes the toolkit as it is:** `shell_mac.m` with `-Wall -Wextra -Werror`, no output, without the three
  lines of entry 3 added by hand (they are in the branch).
- **Tests: 36 of 37, and 91 of 91.** The one that fails is new (below).
- **The probe on main does not compile:** 4 errors in `mac/ui-probes/system/probe.m`, mended by two lines in a scratch copy.
- **`sysprobe check`: "41 ok, 1 failed", twice, not "42 ok, 0 failed".** The failing line both times:
  `FAIL  picture dragged to a program: it can take the bytes`.
- **Memory: a still Blood window is 48.8 MB; while it draws, 355 MB.** A bare Metal window that draws is 203 MB and falls to
  33 MB when still. A bare SwiftUI window is 19 MB, a bare AppKit one 15 MB, drawing or not.

## 1. Compiler and tests

| Command of `system.md` step 1 | Result |
|---|---|
| `xcrun clang -std=c23 -fobjc-arc -Wall -Wextra -Werror -fsyntax-only pkg/ui/mac/shell_mac.m` | no output, exit 0 |
| `blood test pkg/ui/mac_smoke_tests.blood pkg/ui/mac_shell_tests.blood` | picked 37, passed 36, **failed 1** |
| `blood test pkg/ui/system_tests.blood pkg/ui/system_host_tests.blood pkg/ui/window_host_tests.blood pkg/ui/app` | picked 91, passed 91 |

The failing test, `system-mac-2/tests-1.txt`:

```
ui.mac_shell_tests.macOS app-quit UI_QUIT_APP, Dock reopen, window tabbing opt-out, and OpenType font features
  fail cases=1: blood failure: assert failed ... (pkg/ui/mac_shell_tests.blood:2303)
68 != 0
```

The test's own C program returns 68 at its last line. It gets there after `send_self_quit_ae` succeeds with error 0 and
"app_lifecycle_mac=1" is printed: the program then waits ten times 100 ms for the quit to end the process, and it is still
running. So everything before the quit passes, and the process does not end within a second of the quit Apple event.
Run once. Not run at `0236ff9a` (the instruction asks that only for the last command's tests).

## 2. The probe

`mac/ui-probes/system/build.sh` as written fails at the link step, `system-mac-2/build-as-written.txt`:

```
probe.m:81:5: error: use of undeclared identifier 'memset_s'; did you mean 'memset'?
probe.m:81:35: error: too many arguments to function call, expected 3, have 4
probe.m:476:2: error: expected identifier or '('
probe.m:477:1: error: extraneous closing brace ('}')
```

The mend, in a scratch copy of the folder (`system-mac-2/probe_m.diff`); nothing on main was changed:

```diff
+#define __STDC_WANT_LIB_EXT1__ 1 // memset_s
 #import <Cocoa/Cocoa.h>
@@ -473,7 +474,6 @@
         [NSApp terminate:nil];
         later(3.0, ^{ finish(false); });
     });
-});
 }
```

With it the probe builds and `sysprobe check` ends, in both of two runs (`check-1.txt`, `check-2.txt`):

```
    searched 499 MB
    pieces of the pictures' mark left in memory: 18
ok    picture dragged to a folder: one file, named, every byte, nothing beside it
FAIL  picture dragged to a program: it can take the bytes
...
41 ok, 1 failed
```

- The 41 others are `ok`, among them all of the new Mac code's lines: second window, Cmd+?, the window's frame kept, no
  window and the app stays, the Dock click, quit heard first, idle time, the Help menu, the chip carried inside the window,
  the native view taking and giving back the keyboard.
- **Pieces of the pictures' mark left in memory: 18** both times, which by the text's reckoning is three whole copies.
- **AppKit wrote 30,720 lines to stderr in each run**, all within the picture steps: "Bad colorspace name NSNamedColorSpace"
  6,144 times, "Unrecognized colorspace number -1" 6,144, "Unrecognized colorspace number -2" 6,144, "Unknown number of
  components for colorspace model -1" 12,288. They are left out of `check-1.txt` and `check-2.txt`. Whether they bear on the
  failed line was not looked into.
- Size of the probe: 1,744,549 bytes, 1,744,517 after `strip -x`.

Links by a bundle (step 2's second half) were not run again; they passed in the first run.

## 3. Memory (step 4, entry 14)

`memory.sh <probe folder> 2` from the same scratch copy. `bare.m` and `swiftui.swift` compiled first time, no output. Ten
cases, two rounds, each case a process of its own, read at 5 s ("drawing") and at 12 s ("still"). MB. The two rounds agree
to 0.5 MB in every cell; round 2 is shown, the whole of both in `system-mac-2/memory.txt`.

| Case | Moment | Footprint | Peak | graphics | IOSurface | IOAccel |
|---|---|---:|---:|---:|---:|---:|
| bare-appkit | drawing | 15.7 | 15.7 | 0.0 | 0.1 | 0.1 |
| bare-appkit | still | 15.3 | 15.7 | 0.0 | 0.1 | 0.1 |
| bare-swiftui | drawing | 19.2 | 19.2 | 0.0 | 0.1 | 0.1 |
| bare-swiftui | still | 18.9 | 19.2 | 0.0 | 0.1 | 0.1 |
| bare-metal | drawing | 203.5 | 203.5 | 170.1 | 12.4 | 3.1 |
| bare-metal | still | 33.1 | 203.5 | 2.1 | 12.4 | 0.9 |
| bare-metal-draw | drawing | 202.8 | 202.8 | 169.4 | 12.4 | 3.2 |
| bare-metal-draw | still | 32.5 | 202.8 | 1.4 | 12.4 | 1.0 |
| blood | drawing | 355.1 | 355.1 | 311.1 | 12.3 | 4.7 |
| blood | still | 48.8 | 355.2 | 7.1 | 12.3 | 2.3 |
| blood-never-ticks | drawing | 41.6 | 348.0 | 7.1 | 6.1 | 1.6 |
| blood-never-ticks | still | 37.5 | 348.0 | 7.1 | 6.1 | 1.6 |
| blood-large | drawing | 384.1 | 389.9 | 312.3 | 39.1 | 4.7 |
| blood-large | still | 77.8 | 389.9 | 8.3 | 39.1 | 2.3 |
| blood-2-drawables | drawing | 355.3 | 355.3 | 311.1 | 12.3 | 4.7 |
| blood-2-drawables | still | 48.9 | 355.3 | 7.1 | 12.3 | 2.3 |
| blood-opaque-layer | drawing | 354.9 | 354.9 | 311.1 | 12.3 | 4.7 |
| blood-opaque-layer | still | 48.6 | 355.0 | 7.1 | 12.3 | 2.3 |
| blood-no-backdrop | drawing | 355.2 | 355.2 | 311.1 | 12.3 | 4.7 |
| blood-no-backdrop | still | 48.8 | 355.2 | 7.1 | 12.3 | 2.3 |

Against the guesses in `system.md`:

| Guess | What the table says |
|---|---|
| Metal's driver costs this much in any program that draws | In part. A bare Metal window that draws has 170 MB of "owned unmapped (graphics)"; Blood has 311 MB, so 141 MB more is Blood's |
| it goes away when nothing is drawn | **Yes.** Blood falls from 355 to 49 MB within five seconds of standing still; bare Metal from 203 to 33 |
| a window that never ticks never pays it | Not quite: `blood-never-ticks` reads 41.6 MB at 5 s, but its peak is 348 MB, so it paid once at the start and gave it back before the first reading |
| Blood's shaders and pipelines | Fits: `blood` high, `bare-metal-draw` lower by 141 MB, the three layer cases unchanged |
| the see-through canvas | No: `blood-opaque-layer` equals `blood` to 0.2 MB |
| the views behind the canvas | No: `blood-no-backdrop` equals `blood` to 0.2 MB |
| three drawables | No: `blood-2-drawables` equals `blood` to 0.2 MB, IOSurface 12.3 both |
| Blood is lighter than SwiftUI | **No.** Still: Blood 48.8 MB, bare SwiftUI 18.9, bare AppKit 15.3. Drawing: 355 against 19 |

Two cautions. The three layer cases match `blood` in every column to a tenth, IOSurface included, where two drawables should
show one drawable fewer: whether those options took effect in the probe was not checked. And `bare-swiftui` is an empty
window, not a list that scrolls, so it is the floor for SwiftUI and not a like-for-like page.

The larger window (1400 by 900) adds 29 MB still and 29 MB drawing, nearly all of it IOSurface (39.1 against 12.3).

Whole summaries while drawing: `system-mac-2/vmmap-blood.txt`, `vmmap-bare-metal-draw.txt`, `vmmap-bare-swiftui.txt` (local
paths replaced).

## Not run

Step 2's links by a bundle, step 3 beyond the size, step 5 (a person). The failing test at `0236ff9a`. A third run of
anything.
