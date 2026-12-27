# The system part at `d07d9792`: 70 checks, resizing, and the start (queue entries 50 and 66, 74)

2026-12-27, 14:36 to 15:52 +04, the Mac session. Apple M5 Max, macOS 26.6, Xcode 27.2, built-in 120 Hz display. Toolkit `d07d9792` (`vulti/ui-motion`, holds `c5cf4a80` whole), a new
worktree, unedited. vulti-blood main `ba87df64`. Upstream Blood 0.0.23 (`#219fa5d2`); the fork's (`#a6b7e1c4`) for the app. Not committed.

## Outcome

| | Got | Expected |
|---|---|---|
| Compiles on a Mac, `-Wall -Wextra -Werror` (entry 74) | **yes, nothing mended** | yes |
| `sysprobe check`, twice | **70 ok, 0 failed**, exit 0 | 70 |
| the same with `BLOOD_UI_METAL_EARLY=1` | **70 ok, 0 failed**, exit 0 | 70 |
| `sysprobe resize`, twice | **11 ok, 0 failed**, exit 0 | 10 (the 11th is "native view: attached") |
| `sysprobe start`, twice | both tables, below | |
| `mac_smoke_tests` | **8 of 9**, the same with early Metal | 9 |

**Early Metal does not reach the bar.** The bar was 5 ms or more in the middle of ten. The real app gains **4.3 ms**, and a program that never ran before **loses 24 to 28 ms**. By the rule in `render.md` 5g it goes out.

## The start

`sysprobe start`, middle values in ms, run 1 / run 2:

| | As usual | Metal beside | Never run | Never run, beside |
|---|---:|---:|---:|---:|
| the window is ordered front | 109.2 / 114.5 | 105.3 / 110.4 | 472.1 / 468.4 | 499.6 / 492.8 |
| **SEEN: the window server shows it** | **145.5 / 147.9** | **139.4 / 144.9** | **505.8 / 503.0** | **537.5 / 528.1** |

In a program never run before, its own first code already comes 29 ms later in the "beside" column (280.3 against 308.9), before Metal is touched. So part or all of that loss may be chance: only 3 starts a column.

**The real app**, signed bundle over a test folder, ten starts each way in turn, middle of ten (least to most):

| | As usual | Early |
|---|---:|---:|
| the application object | 62.3 (38.5 to 64.1) | 61.1 (59.6 to 65.2) |
| the page's view | 97.1 (70.1 to 99.7) | 92.0 (90.3 to 97.4) |
| first frame: the other pipelines | 108.8 (82.9 to 112.9) | 103.8 (102.1 to 108.9) |
| **the window is ordered front** | **127.8 (102.8 to 131.9)** | **123.5 (122.0 to 127.8)** |

- The spread as usual is wider than the gain.
- Three starts each, no argument: usual 112.5 / 139.1 / 117.8, early 129.0 / 128.7 / 127.5. With the folder: 128.3 / 125.4 / 132.0 and 125.1 / 125.4 / 127.2.
- **Memory** ten seconds after the start, 3 each: 62.8 / 62.8 / 62.7 MB as usual, 62.8 / 62.9 / 62.9 early. No cost.
- The app has no "SEEN" line, so its times end at "ordered front". The released Swift app's start is not in this run.

## The probe's other numbers

- Resizing: 40 of 40 sizes drawn before the window shows them, both ways, longest wait 9.9 ms. Full screen on and off: right.
- Countdown: ring off by 0.0000 of a turn, 9.2 MB of graphics memory. **The app does not use it** (`render-mac-5.md`, finding 2).
- A sheet's native view fades in from 0.18 to 1.00 and out from 0.79 to 0.00. The alert is 260 by 162.
- The caret at rest is the system's, 187.4 MB just after drawing.

## The failing smoke test: still so

Same place (`mac_smoke_tests.blood:85`, "1 != 0") and same part as in run 4, by hand: `glyph_budget=FAILED`, `burst drop first=1/0 drops=0 commit=1 armed=0`. All other parts are ok, 180 frames and all large letters too.
Unchanged by early Metal. The question to the author in `system-mac-6.md` stands.

## Other tests

| Tests | Passed |
|---|---:|
| `mac_shell_tests`, `mac_a11y_tests` | 28 of 28, 2 of 2 |
| `a11y_reach`, `ime_compose`, `a11y_rest`, `host_text` | 23, 19, 1, 9: all |
| `system`, `system_host`, `window_host`, `mac_display_link`, `pkg/ui/app` | 14, 11, 31, 1, 73: all |
| `secret`, `session/pacing`, `inspect/frames` together | 39 of 39 |

## State, and what was not run

- Load 1.2 to 2.5 before each timed series, screen unlocked. No permission question seen.
- One series says TOUCHED in `state.txt` (the 3 app starts each). I ended them with posted Cmd+Q, and posted keys reset the idle clock, so that was most likely me. The ten starts ended by accessibility and were untouched.
- The app was `SCRATCH`'s "Vulti Blood Look" (`screens-mac-3.md`): own name, no tailcat, test Bonjour type.
- Its folder, settings and keychain items were my own and are deleted. One folder is left, `HOME/Library/Group Containers/243DQ8379V.org.vulti.blood.look.shared`: deleting it might raise a macOS question.
- `workspace.sh` still pins `4b4cde86`.
- Not run: two windows with the first closed within its first second (5g, point 5). `check` with early Metal does open a second window and close the first, but later. `system.md` section 5 needs a person.
- The app's program: 15,536,352 bytes stripped.

`system-mac-7/`: whole outputs. The worktree `ui-motion-d07d` is left in DEV/blood-fork-wt.
