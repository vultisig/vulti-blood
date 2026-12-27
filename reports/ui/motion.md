# Motion: what there is, what is proposed, what will not be done (topic render)

For decision 46. Read on 2026-12-27: the toolkit at `83610231` (vultisig/blood, `vulti/ui-render`), the Swift app at vultisig/vulti `3f6bfc16`. **What is built is listed in 5.**

## 1. The shape for the screens

**Motion follows from what `draw` declares. No message says "animate".** A page says who it is and how deep it lies; the toolkit compares that with the last frame and knows whether it was a step in, a step back or something else.
So it cannot be forgotten, cannot run twice, and turns round by itself when the state does.

```blood
v.pages("main", s.page_key(), ui.Page { depth: s.depth(), private: s.unlocked() }) { mut v => draw_page(s, mut v, c) }
v.shared("tile:${id}")                                    // on a row's tile and on the page's: the one grows out of the other
v.sheet("edit", s.sheet_key(), ui.Sheet { style, w, h }, .Some(.Close)) { mut v => draw_sheet(s, mut v, c) }   // "" = none; call it every frame
let row = v.style(ui.Style { .. }.moves())                // a list's row: comes, goes and changes its place
v.rolling("code", "123 456", style)                       // each character that changes rolls over
v.swap("copy", if copied { "tick" } else { "copy" }, ui.Swap.pop()) { mut v => v.symbol(..) }   // the tick springs in
v.swap("pw", if shown { "letters" } else { "dots" }, ui.Swap.fade()) { mut v => .. }            // reveal and hide
let st = ui.Style { press: ui.Press.soft(), .. }          // every button: 0.95 and 0.55
```

- `page_key()` is any text that is another one for another page (`"list"`, `"login:42"`). `private: true` says that the page shows what a locked window must not.
- **Ids:** what is in a page lies under `<parent>/<name>/<key>`; in a swap under `<name>/<key>` too; in a sheet under `<name>/mid/<key>`. `v.scope_id()` inside gives it. The key is part of the id because that is how the two pages are told apart.
- `v.pages` and `v.sheet` fill the space there is. The first page of a place is just there; only a change moves.
- The distance is one number, `Page.travel`: 0.25 of the width with a fade; 1.0 puts the pages side by side, as on an iPhone.
- Nothing is kept in the app's state, and there is no timer to forget. "Reduce motion" needs nothing from the screens.

## 2. What there is

| In the toolkit today | How | Limits |
|---|---|---|
| Springs that keep place and speed when turned round, and three fixed curves | `Spring`, `eased` | none |
| A number that moves | `v.spring` | calls `draw` at every refresh |
| A node slides to its new place, changes size, colour, radius, border, scale | `Style.animate`, `transition` | without `draw` |
| A node appears: fades, comes from below, grows | `fade_enter`, `enter_dy`, `enter_scale` | not from the side |
| A node leaves: fades where it was | `fade_exit` | **it cannot move or shrink**; it is a painted copy that nothing can press, no screen reader sees, and that holds dots for a secret |
| One node grows out of another | `v.shared` | its box; what is inside moves along, unscaled |
| Rolling number | `ui.kit.Odometer` | wants state and a tick in the app |
| Hover and press | colours and opacity | at once, not eased; **no scale** |
| Push, sheet, lock | - | **none** |

| In the Swift app (`apple/Shared/UI`) | Count |
|---|---|
| Fades, some with a scale of 0.96 or 0.97 or an offset of 16 or 24 | 13 places |
| Push and pop: `NavigationStack`, the system's own | the vault, its settings, the forms |
| Sheets, the system's own | 38 |
| Every button: 0.95 of its size, 0.55 opaque, 0.06 s down and 0.18 up | `pressEffect` |
| A tick or cross that springs in; a pulse; three dots on a wire | RootView |
| Symbol that turns into a tick | one, HealthViews 271 |
| Shared elements (`matchedGeometry`), keyframes, scroll effects | **none** |
| Haptics on the Mac | one, a code scanned |
| Reduce Motion | not asked for in its own code; SwiftUI does what it does |

So most of what is proposed here is more than the Swift app has: rows for `visual-differences.md`, as wanted by decision 46.

## 3. The set

Times are of the spring, bounce 0 unless said. All are springs, so all can be turned round midway with their speed kept.

| Motion | What is seen | Curve | How |
|---|---|---|---|
| **Push, pop** | the old page moves a quarter of the width away and fades, the new one follows from the other side; the other way round going back | 0.35 | new: `v.pages`; the old page is a painted copy, so it costs no `draw` and answers no click |
| **Swipe back** | the page follows two fingers, the one under it comes along; let go past half or with speed it goes, else it returns | the finger's, then 0.35 | second stage: needs the wheel's sideways part and a draw of the page under it |
| **A row opens** | its tile travels into the page's head while the pages change | 0.4, bounce 0.12 | `v.shared`, in the same change |
| **Sheet** | rises an eighth of its height from 0.96 of its size, what is behind dims to 0.28 black; falls faster | 0.34, bounce 0.16; 0.2 down | new: `v.sheet` |
| **List** | a new row fades in and pushes the others apart; a gone one fades and they close up; a moved one travels | 0.3 | `Style.moves()` |
| **Reveal** | dots fade out, letters rise 4 pt into place, and back | 0.2 | the two are different nodes; the copy that fades holds dots, both ways |
| **Copied** | the symbol shrinks away, the tick springs in | 0.3, bounce 0.3 | new: `v.swap` |
| **Lock** | see 4 | 0.3 | `private` |
| **Unlock** | the list rises from 0.96 with a fade | 0.4 | `v.pages`, depth 0 to 1 |
| **A code changes** | each digit that is another rolls up | 0.3 | new: `v.rolling` |
| **Hover, press** | colour eases in 0.12; press as the Swift's | 0.06, 0.18 | new: `Style.press` |

**With Reduce Motion:** no travel, no scale; pages, sheets, reveal and the tick cross-fade in 0.15 s; the list and the digits change at once.

## 4. Locking

**The first locked frame holds nothing of the vault: no letter, no symbol, no picture, not even as dots, and no row.** The page says `private: true`; when it goes, one plain box in its own colour shrinks to 0.96 and fades (decided by the coordinator, so that the locked frames tell
neither how many rows there were nor where). A page or sheet that was still leaving at that moment is gone at once. It is the same with and without `Scene.forget_drawn` in that frame; with Reduce Motion the box only fades.
**Secure's review (`motion-secure.md`) found that this was not so in four cases without `forget_drawn`; mended in `5bdff386` with secure's patch and tests:** the place gone with its page, a private page inside an ordinary one that leaves, a page that keeps its key and only loses `private`, and a frame no message caused. The app still calls `forget_drawn`: it empties the memory.

## 5. Built (vultisig/blood, branch `vulti/ui-motion`, tip `c7b92f6f`, with `vulti/ui-all` 7de2d60d and `vulti/ui-system` c2c29570 in it)

| | Where | Test |
|---|---|---|
| Push, pop, lock, unlock: `v.pages` | `pages.blood`, `slab/turns.blood` | end state, turned round midway, a message midway, three in a row, locked, less motion, full width |
| Sheet with dimming, closed by a click beside it: `v.sheet` | `pages.blood` | end state, opened again on its way out, clicks |
| A row's tile grows into its page's | `v.shared`, now not faded in with the page | first and last frame, not seen twice |
| Swipe back: `v.pages_back` | `swipe.blood`, `pages.blood` | follows, goes, returns, thrown, refused, caught, cancelled, locked meanwhile, five ways that are none |
| `v.swap`, `v.rolling` | `pages.blood` | end state, a third digit midway, the tick goes past its size once |
| `Style.press` | `routing/projection.blood` | in, out, let go on the way in |
| `Style.moves()` | `pages.blood` | order turned and turned back midway, a row gone and back |

A page that leaves is drawn from what the last frame showed of it: boxes, texts, symbols and pictures. Native views go with it. **Canvases and triangles in it are gone at once** (a one-time code's ring, a chart): they are not copied.
It lies above the page that comes, so at `travel: 1.0` the two stand side by side; the iPhone's overlap, where the old page goes only a third of the way beneath the new one, is not built.

**Checked here at `c7b92f6f`:** 2,239 of 2,240 tests of `pkg/ui` pass, in four runs (the compiler ran out of this machine's 15 GB on all at once; the one that fails needs clang 19, as before). All 123 broken copies are caught (one only after its test was made to look at more than a frame, `6837716f`, which changes nothing else). The times below are of `c1ee2292`, before the merges, secure's and a11y's mends and the swipe.

Work of the app and the toolkit for one frame, without a window, 120 Hz, release build, on this Linux machine. It says nothing of the display or the GPU:

| Scene | Median ms | Slowest of a hundred | Most |
|---|---|---|---|
| `push`, the old way: `draw` at each refresh | 0.110 | 0.147 | 0.343 |
| `pages` | 0.032 | 0.088 | 0.127 |
| `sheet` | 0.037 | 0.109 | 0.170 |
| `rows` | 0.035 | 0.177 | 0.209 |
| `lock` | 0.022 | 0.077 | 0.097 |

**A shown password of 64 characters**, since its runs are marked as a secret's: the encoder's part goes from about 18 to 22 µs a frame (three runs each, same machine), 4 µs of 8,300. What the Mac's text system takes to set 64 letters anew at every frame cannot be measured here; it is the larger part by far, and has a pair of scenes now (`letters`, `secret`).

A refresh at 120 Hz is 8.3 ms. So a page costs under a third of the way the bench did it before. `rows` allocates once, when the first interrupted move is interrupted.

**The swipe back** (`v.pages_back`, `swipe.blood`), for a trackpad: past 6 points it is known whether a scroll goes sideways; then the page follows the fingers one to one, the one before it comes along, and `draw` has run once for it. Let go past half, or with the speed that
would bring it there in 0.15 s, it sends the app's message; if the app does not change the page, it returns. It can be caught on its way back. Not under a sheet, not on the first page, not by a mouse wheel. **Not yet:** touches on the iPhone (its host sends no sideways movement),
macOS's own setting "Swipe between pages", and inside `View.scope`.

**A screen reader** is told, from the first frame of a change, where things will stand (`a11y-motion.md`, all five faults mended; a11y's GO on `c7b92f6f`). Since `d07d9792` it hears nothing of a page that fingers push about.

Colour under the pointer still changes at once, as the Mac's own lists do.

**On a Mac (`render-mac-5.md`, `render-mac-6.md`):** `push`, `pages`, `rows` 0 to 2 late frames; at Lock one plain box in every picture filmed; the swipe follows one to one and leaves clean; a frame without a drawable comes again.

**Known differences, listed and left:**

- **`sheet` and `lock`: about 6 late frames in 6 s**, one at each start after a short rest: the second picture is shown 16.7 ms after the first, however early it is handed over. A second frame sent at once did not help and made later ones wait 8 to 9 ms; taken out.
  What is left would be to hold the first picture back by one refresh. Not done: a person feels a late answer more than one double-length step at its start.
- **The first letter after a rest of 2.6 s comes 5 to 9 ms later** than one in flow. Handing it over with the window's transaction changes nothing. Cause unknown.
- **Two arcs in a picture of a wholly covered window**, 8 of 8. Nobody sees it on the display; the second attempt changed nothing and is taken out.
- In `pages` the page that leaves lies over the flying badge for a moment.

## 6. What it costs, and the bar

- **Memory:** frames hold some 173 MB of the driver's while they come and 1 to 1.5 s after. A change of page is such a burst anyway, by its press.
- **At rest nothing moves through Metal.** None of the motions repeats. What must tick is Core Animation's.
- **`draw` runs once for each, not at every refresh.** The engine moves what was declared.
- **Each is a scene in `ui-frames`** (`pages`, `sheet`, `rows`, `lock`), against the bar of decision 40: 0 or 1 late frames in 5.5 s, on the Mac.
- **Each has a test** of where it ends, of being turned round midway without a jump, of Reduce Motion, and a broken copy.

## 7. What I would not do

| Not | Why |
|---|---|
| Anything that moves by itself at rest: shimmer, breathing, drifting backgrounds | decision 46: it would hold the 173 MB for good |
| Blur that grows or fades (iOS's page blur) | the blur is made anew for the whole window at each frame; not measured yet, the glass bars alone took a tenth of a millisecond more. Glass stays where it is still: bars, and a sheet's edge |
| Growing the whole row into the whole page, letters and all | letters are drawn for one size; scaled each frame they shimmer, or cost a new drawing each frame. The tile travels, the page fades |
| Rows that come in one after the other when a list opens | it makes the list later to read, each time. Wanted once, after unlocking? Then six rows at most, 25 ms apart |
| A shake for a wrong passphrase | it says no more than the words, and moves what is being typed into |
| Haptics on the Mac | only a trackpad has them, and the Swift app has one place |
| Sound | nobody asked |
| Motion that waits for the end of another | every change must be able to interrupt |
| A shown password in any painted copy | it holds dots, always |

## 8. Answered

A: one place, `draw_all` (`page_key()` and `depth()` come). Coordinator: one plain box at a lock; a quarter of the width on the Mac, the whole width with the swipe on the iPhone.
