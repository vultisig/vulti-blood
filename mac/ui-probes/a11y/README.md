# Accessibility and input methods of the fork's `ui`

| | |
|---|---|
| `run.sh` | on a Mac: builds the test screen, works it from outside, says yes or no |
| `desk/`, `ws.sh` | the test screen, its windowless tests, `expected.txt`; the workspace it is built in |
| `ax.swift` | works the window through the interface VoiceOver uses |
| `build.sh`, `rows.m`, `fake/`, `mrc.py` | on Linux: runs the toolkit's own `a11y_mac.m` over GCC's Objective-C runtime and a hand-written stand-in for AppKit |
| `ime.m`, `cut.py` | the same for the input method's methods, cut out of `shell_mac.m` as they stand |
| `broken.sh` | 38 deliberately broken copies; each must be caught |
| `bench/` | what the tree costs each frame |

Reports: `reports/ui/a11y.md`; steps for the Mac: `reports/handoff/mac/ui/a11y.md`.
