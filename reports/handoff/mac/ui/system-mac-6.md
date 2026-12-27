# The system part at `a925b2d4`: the countdown run by macOS (queue entry 52)

2026-12-27, 12:12 to 12:14 +04 (the two checks), the Mac session. Apple M5 Max, macOS 26.6. Toolkit: `a925b2d4` (`vulti/ui-system`), a new worktree, unmended.
vulti-blood main at `f84be38f` (holds `c4008b51`). Blood: upstream 0.0.23 built from source here. All builds in scratch copies.

## Outcome

- **`sysprobe check`: "62 ok, 0 failed", exit 0, twice.** Nothing on stderr.
- **Apple's compiler takes it as written.** `shell_mac.m`, `metal_mac.m`, `smoke_mac.m`, `a11y_mac.m` with `-Wall -Wextra -Werror`: no output. The probe builds. Nothing was mended.
- **`mac_smoke_tests`: 8 of 9. One test fails**, the same at `6b9e8120`. See below: the test expects the old copy pass, and it points at a question for the author.

| Tests | Picked | Passed |
|---|---:|---:|
| `mac_smoke_tests` | 9 | **8** |
| `mac_shell_tests` | 28 | 28 |
| `mac_a11y_tests`, `a11y_reach_tests`, `ime_compose_tests` | 40 | 40 |
| `system_tests`, `system_host_tests`, `window_host_tests`, `pkg/ui/app` | 122 | 122 |

## The countdown

The line before the `countdown:` lines, run 1 and run 2:

```
countdown: ring off by 0.0000 of a turn at most, 4 numbers seen in 3 s, 8.9 MB of graphics memory
countdown: ring off by 0.0000 of a turn at most, 4 numbers seen in 3 s, 9.6 MB of graphics memory
```

- **Ring against clock:** 0.0000 of a turn. **Graphics memory while it ticks:** 8.9 and 9.6 MB, against a goal of under 40.
- All five lines `ok` in both runs: macOS runs it, not Blood; the ring is where the clock is; its number changes each second; ticks each second keep no drawing memory;
  gone with the page's own.

## The caret

```
caret: NSTextInsertionIndicator at 35.1 233.9, 1.5 by 20.0, mode 0, window key 1, 187.2 MB of graphics memory     (run 2: 187.9)
ok    caret: at rest it is the system's
ok    caret: Blood's while letters come
ok    caret: the system's again, further on
```

The 187 MB are those of a window that has just drawn. Whether they go while the caret blinks on is not in this output and was not measured apart.

## The failing smoke test

"the headless Mac host renders fonts, an uploaded image and moving strokes, ..." (`mac_smoke_tests.blood:85`): `1 != 0`, the exit code of `smoke.bin --metal-startup`. 6 of 6 times. One part of it says:

```
glyph_budget failed: burst drop first=1/0 drops=0 commit=1 armed=0 shift=0 gen=1/1 count=0
glyph_budget failed: drop backoff ... burstdrop=0 ...
```

- **Cause:** this part drops a frame for want of a drawable, then expects its new glyphs to wait as staged copies and a retry to be armed. Glyphs are now written by the CPU, so nothing is staged and
  nothing is armed. `smoke_mac.m` did not change between `6b9e8120` and `a925b2d4`.
- **Shown by a trial:** with `atlas_by_cpu` forced to false in a scratch copy, `glyph_budget=ok`. (`atlas_clear` fails instead; that trial is no mend.)
- The test stops there, so I ran its other parts by hand: 180 frames and all the large letters are right.
- **For the author, by reading only:** a frame with new letters whose `nextDrawable` gave nothing used to come again by itself. Now I find nothing in Blood that repeats it. If that frame carried a changed
  secret, the old one would stay until the next frame. I did not provoke it in a real window, and no film showed it (`render-mac-4.md`).

## State, and what was not run

- Load under 4, screen unlocked, nobody at keyboard or mouse during either check. No permission question that I know of; I watch the window list, not the screen.
- Not run: `system.md` section 5 (with a person). `parts .. upload`: it ran in `system-mac-4.md` and does not use the toolkit's renderer.
- The probe after `strip -x`: 2,082,005 bytes (1,996,149 at `5ae75d24`).

`system-mac-6/`: the whole outputs. SCRATCH and DEV stand for local paths. The worktree `ui-system-a925` is left in DEV/blood-fork-wt, unedited.
