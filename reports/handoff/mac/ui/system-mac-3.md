# The system part at `be6544f2`, what the graphics memory is, and the menu words (queue entries 19 and 23)

2026-12-27, 01:58 to 02:08 +04, the Mac session. Apple M5 Max, macOS 26.6. Toolkit: vultisig/blood `vulti/ui-all` at
`be6544f2`, a new worktree, unmended. vulti-blood main at `28499ba3`, nothing of it mended. Blood: upstream v0.0.23 built from
source here. Screen unlocked, nobody at the keyboard; the two system dialogs still on screen. NOT pushed by the Mac session
(see `QUEUE-mac-unpushed.md`).

## Outcome

- **clang: no output. Tests 37 of 37 and 94 of 94** (the app-quit test that failed at `a867a941` passes).
- **The probe on main builds as it is** (the two faults of the last run are mended there).
- **`sysprobe check`: "47 ok, 2 failed", twice, the same lines; not "49 ok, 0 failed".** Whole output: `system-mac-3/check-1.txt`,
  `check-2.txt` (AppKit's colour-space lines are gone: 0 lines on stderr now).
- **Graphics memory:** 173 MB comes with the first empty pass, 128 to 132 MB with the copy pass into the glyph atlas in each
  frame, 16 MB with the blur pipeline's first draw, 8 MB with the first pipeline. All of it goes 1 to 1.5 s after the last
  frame, at once when the queue is let go, and comes back whole with one frame.
- **`menu-words.tsv`: 550 lines, 50 for each of 11 languages**, no compile error, nothing on stderr.
- `parts.sh` and `menuwords.sh` are not executable on main (mode 100644): run here through `sh`.

## The two failing lines

```
    6 pieces at 0x16ec28000, 8176 KB, region kind 30, share mode 2
    searched 483 MB
FAIL  memory: nothing of the pictures' mark before a picture came
```

Six pieces, one whole copy by the text's reckoning, are found before any picture has come, in a region of kind 30 (the
stack, by vmmap's numbering) of 8,176 KB. The same six pieces at the same address are listed in the later searches too.

```
    Blood's provider: written 1, types com.apple.NSFilePromiseItemMetaData ...promised-file-name ...
    the same, bytes at once: written 1, types ...
    a plain item that gives when asked: written 1, types public.png Apple PNG pasteboard type public.tiff ...; read in this process: every byte
    another program got: from Blood's provider nothing, with bytes at once every byte, from a plain item every byte
FAIL  picture dragged to a program: another process gets every byte
```

Another process gets nothing from Blood's provider, and every byte both from the same provider with its bytes given at once
and from a plain item.

"pieces of the pictures' mark left: 12 by AppKit alone, 12 after Blood's drop" (was 18 at `a867a941`).

Stripped probe: 1,813,573 bytes.

## What the graphics memory is for (`parts.sh`, whole output in `system-mac-3/parts.txt`)

The probe's own highest graphics figure is 329.7 to 333.4 MB in `parts`, and 315.7 MB in Blood's own window by its trace;
vmmap gave 311.1 MB in entry 14. Near, as asked.

| Step (copy pass first) | Added, MB | Now |
|---|---:|---:|
| window, device, queue, library; nothing drawn | 0.0 | 0.1 |
| an empty pass, 20 frames a second | 173.1 | 173.2 |
| glyph atlas 2048 by 2048, made | 0.0 | 173.2 |
| a copy pass into it in each frame | 132.3 | 305.5 |
| pipeline `quad_fs` drawn with | 8.2 | 313.7 |
| the six pipelines from `tri_fs` to `image_fs` | 0.0 | 313.7 |
| pipeline `fs_blur` drawn with | 16.0 | 329.7 |
| `fs_frosted`, a second pass | 0.0 | 329.7 |

With the pipelines first the same sum: 8.2 for `quad_fs`, 4.1 for `glyph_fs`, 16.0 for `fs_blur`, then 128.2 for the copy pass.

| When still | |
|---|---|
| after the last frame | all but 7.3 MB is gone within 1 to 1.5 s |
| one frame after that | +322.3 MB at once (that frame takes 20 ms, others 1 to 3) |
| one frame every 0.25, 0.5, 1 s | stays at 330 MB |
| one frame every 2 s | swings between 8.7 and 333 MB |
| one frame every 4 s | down at 8.7 between frames |
| let go: nothing, or the pipelines | gone after 1 to 1.5 s, to 6.8 MB |
| let go: the queue | gone at once, to 5.0 MB |

Blood's own window by its trace: 0.9 MB of graphics up to its first render pass into 1400 by 1120 at 94 ms, 129 MB at 97 ms,
315 MB at 125 ms; then a copy pass and a render pass once a second with no change; 9.4 MB 250 ms after the last one.

Blocks of "owned unmapped (graphics)", 8,192 K each: 38 in Blood's window, 21 in a bare Metal window.

## Menu words (`menuwords.sh`)

Compiled first time. `system-mac-3/menu-words.tsv`: 550 lines, 50 a language for en, de, es, fr, it, ja, ko, nl, pl, pt-BR,
zh-Hans. The script's own lines on where the German words live are in `system-mac-3/menuwords.txt`. The bundle has its own
id (`org.vulti.blood.menuwords`), signed ad hoc; it was started 11 times and changed no setting.

## Not run

Step 2's links by a bundle; step 5; a third run.
