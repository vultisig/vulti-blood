# Accessibility and input methods of the fork's `ui`

| | |
|---|---|
| `run.sh` | on a Mac: builds the test screen, works it from outside, says yes or no |
| `desk/`, `ws.sh` | the test screen, its windowless tests, `expected.txt`; the workspace it is built in |
| `ax.swift` | works the window through the interface VoiceOver uses |
| `build.sh`, `rows.m`, `fake/`, `mrc.py` | on Linux: runs the toolkit's own `a11y_mac.m` over GCC's Objective-C runtime and a hand-written stand-in for AppKit |
| `ime.m`, `cut.py` | the same for the input method's methods, cut out of `shell_mac.m` as they stand |
| `compose.m` | those methods and the event pump together, on the stand-in of `blood/ui_secure/keys.m`: Japanese, a dead key, a held key, a burst that ends in a password |
| `broken.sh` | 51 deliberately broken copies; each must be caught |
| `area_away.blood` | does a note's text come back after a sheet, and go when the editor goes? Fails at 5ae75d24 (`reports/ui/a11y-text-area.md`) |
| `bench/` | what the tree costs each frame |

Reports: `reports/ui/a11y.md`; steps for the Mac: `reports/handoff/mac/ui/a11y.md`.
