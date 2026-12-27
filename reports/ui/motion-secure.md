# Motion and secrets: a review (vulti/ui-motion c1ee2292, vulti/ui-system c2c29570)

The tests were run again on `bce82c30`, which holds both: the same findings, and the same mend.

2026-12-27, by secure. Read: `slab/turns.blood`, `pages.blood`, the changes of `motion.blood`, `encode.blood`, `projection.blood`, `reserve.blood`, `ui_frame_sig.h`, and the native views. Tests on Linux; no Mac.

**Verdict: with `forget_drawn` in the frame that locks, as the app does it, the lock is clean. Without it, it is not always, against 4 of `motion.md`. One small change mends that; please take it before the merge.
One low finding beside it.**

## 1. To mend: a lock without `forget_drawn` can show what was open, for up to 0.3 s

`leaves_bare` looks for the private page only where its place is still declared, and only in a frame that a message caused. Left on the screen, as texts / symbols / pictures / native views:

| The locked window comes about | with `forget_drawn` | without | without, a page still leaving |
|---|---|---|---|
| another page in the same `v.pages` (as written for the app) | nothing | nothing | nothing |
| without that `v.pages` at all | nothing | **1 / 0 / 0**, with c2c29570 also **1 native view** | **23 / 1 / 1** |
| the private page lies in an ordinary one, and that leaves | nothing | **22 / 1 / 1** | **22 / 1 / 1** |
| the page keeps its key and only loses `private` | nothing | **1 / 0 / 0** | **23 / 1 / 1** |
| the state changed without a message, and the frame came by a resize | nothing | nothing | **22 / 1 / 1** |

Those are plain words: user names, notes, a one-time code. A `SecretText` among them is dots.

**The mend:** `blood/ui_secure/motion/leaves_bare.patch`, 6 lines. A private page went if no private page has its id now, whatever became of its place, and that is asked in every frame. With it all of the table is "nothing", also
on `bce82c30`, and `pages_tests` still pass.

**For the app, all the same:** keep `forget_drawn` in the frame that locks. It is what empties the memory; the mend is the second line.

## 2. Low: a secret shown by `secret_text` is worked into the number that tells frames apart

`ui_frame_sig` leaves out runs marked `RUN_SECRET`, so that nothing of a secret is in a number that stays. `View.secret_text` draws a run for each character **without that mark**, and its characters go into the number. It is replaced
by the next picture, so by the locked one; until then it would let somebody with a copy of the memory check a guess. Either the host makes no number for a frame that has such runs (`Window.secret_runs` knows them), or the app shows
secrets by `secret_lines` only (`secure-for-screens.md`), whose runs carry the mark where the host keeps them out of its caches. Seen in the frame's runs; the host's half was read, not run.

## 3. What holds

| Asked | Found |
|---|---|
| a page, a sheet or a swap that goes with a shown secret in it | holds its dots, never letters (test) |
| dots to letters (`v.swap`) | the letters are only in the live node; what leaves is dots, as many as the secret had characters |
| a row's tile that grows (`v.shared`) | a box moves; what is in it is live |
| code digits (`v.rolling`) | a digit that rolls out is a plain character for 0.22 s, as a code on the screen is. **Do not give it a password:** it takes a `str`, not a `SecretText` |
| memory after Lock, one frame with `forget_drawn`: at rest, a page leaving, a sheet closing, a row fading | 0 pieces of the word in all four (test) |
| what pages now keep of every frame (`fade_bytes`, `fade_images`) | grows by way of a wiping copy and is emptied by `forget_drawn` |
| the atlas of glyphs, with a sheet that grows from 0.96 | one size of glyph all the way, so a password's letters are not set anew in their order (test) |
| the recorder | keeps times only |
| native views (c2c29570) | with `forget_drawn` gone in the first locked frame. "A view with a secret is taken out at once" is a **rule in a comment**, not something the toolkit does: a slot in a box with `fade_exit` fades unless the app empties it. The app's two, camera and date, hold no secret |

## 4. Not known here

- **A window that locks while it is covered, minimised or on another desktop.** If no frame is taken then, the system keeps the last picture, and it may be seen for a moment when the window comes back. Not new with motion.
  For the Mac: reveal a test password, cover the window or minimise it, let it lock by itself, bring it back, and film the first moments; look at Mission Control's small picture too.
- The old picture in the window server and the GPU after the locked frame was handed over.

## How

`BLOOD_SRC=<vulti/ui-motion> LOCK_PATCH=<the patch, absolute> blood/ui_secure/motion.sh` puts `motion/lock_tests.blood` beside the toolkit's tests; without the patch 2 of its 6 fail. `motion.sh broken`: 8 wrong copies, all noticed.
Render may take `lock_tests.blood` into the toolkit; it needs `secret_residue_tests.blood` beside it.
