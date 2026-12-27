# Motion: what there is, what is proposed, what will not be done (topic render)

For decision 46. Read on 2026-12-27: the toolkit at `83610231` (vultisig/blood, `vulti/ui-render`), the Swift app at vultisig/vulti `3f6bfc16`. **Sections 3 and 4 are a proposal; what is built is listed in 5.**

## 1. The shape for the screens

**Motion follows from what `draw` declares. No message says "animate".** A page says who it is and how deep it lies; the toolkit compares that with the last frame and knows whether it was a step in, a step back or something else.
So it cannot be forgotten, cannot run twice, and turns round by itself when the state does.

```blood
// In main.blood, once, round everything that is a page. Depth: locked 0, the list 1, a page over it 2, and so on.
v.pages("main", s.page_key(), ui.Page { depth: s.depth(), private: s.unlocked() }) { mut v => draw_page(s, mut v, c) }

v.shared("tile:${id}")                                    // on a row's tile and on the page's: the one grows out of the other
v.sheet("edit", s.sheet_key(), ui.Sheet { on_dismiss: .Close }) { mut v => draw_sheet(s, mut v, c) }   // rises, dims what is behind
let row = v.style(ui.moves(ui.Style { .. }))              // a list's row: comes, goes and changes its place
ui.kit.flip(mut v, "code", "123 456", spec)               // each digit that changes rolls over
ui.kit.swap_symbol(mut v, "copy", if copied { "checkmark" } else { "doc.on.doc" }, 17.0, ink)   // the tick springs in
let st = ui.Style { press_scale: 0.95, pressed_opacity: .Some(0.55), .. }                       // every button
```

- `page_key()` is any text that is another one for another page (`"list"`, `"login:42"`). `private: true` says that the page shows what a locked vault must not.
- Nothing is kept in the app's state, and there is no timer to forget.
- "Reduce motion" needs nothing from the screens.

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
| **Sheet** | rises 40 pt with a fade, what is behind dims to 0.35 black; falls faster | 0.35 up, 0.25 down | new: `v.sheet` |
| **List** | a new row fades in and pushes the others apart; a gone one fades and they close up; a moved one travels | 0.3 | `ui.moves` |
| **Reveal** | dots fade out, letters rise 4 pt into place, and back | 0.2 | the two are different nodes; the copy that fades holds dots, both ways |
| **Copied** | the symbol shrinks away, the tick springs in | 0.3, bounce 0.3 | new: `swap_symbol` |
| **Lock** | see 4 | 0.3 | `private` |
| **Unlock** | the list rises from 0.96 with a fade | 0.4 | `v.pages`, depth 0 to 1 |
| **A code changes** | each digit that is another rolls up | 0.3 | new: `flip` |
| **Hover, press** | colour eases in 0.12; press as the Swift's | 0.06, 0.18 | new: `press_scale` |

**With Reduce Motion:** no travel, no scale; pages, sheets, reveal and the tick cross-fade in 0.15 s; the list and the digits change at once.

## 4. Locking

**The first locked frame holds nothing of the vault: no letter, no symbol, no picture, not even as dots.** The page says `private: true`; when it gives way to one that does not, its painted copy is made of empty shapes: the rows' and the tiles' boxes in their
colours. Those shrink to 0.96 and fade in 0.3 s over the locked page. The words are not copied for it, so there is nothing to wipe, and `Session.forget_texts` works as before. With Reduce Motion there is no copy at all.

Seen from outside, the shapes tell that the list had rows, for a third of a second. If that is too much, `private` leaves no copy and the locked page only fades in: one word to change. **For secure to say.**

## 5. Built

Nothing yet.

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

## 8. Questions

1. **A:** is there one place in `main.blood` where all pages are drawn, and does the state give a key and a depth? If not, what does it give?
2. **Secure:** empty shapes for a third of a second at a lock, or nothing (section 4)?
3. **Owner, by the coordinator:** a quarter of the width with a fade, as here, or the whole width as an iPhone does? The first is calmer in a window 700 wide.
