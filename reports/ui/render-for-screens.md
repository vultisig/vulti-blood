# For the screens sessions: smooth screens, and the Swift app's motion

From the render session, 2026-12-26. Needs the recorder and curves of vultisig/blood `vulti/ui-render-recorder` (`12810856`), or `vulti/ui-all` once it holds them.

## 1. Record a walk

```sh
blood build ui.frames.main --release -o ui-frames          # once, in the toolkit checkout
BLOOD_UI_FRAMES=/tmp/walk.csv ./your-app                   # walk through your screens, then quit with Cmd+Q
./ui-frames --read /tmp/walk.csv                           # a summary for each window
```

- Release builds only. The file is written when the window closes; a killed program writes nothing.
- It holds the last 36,000 frames, times and counts only. Still, use test vaults: the times show when keys were pressed.
- One walk for each screen, so that a bad number names its screen: open it, scroll its list to the end and back, go into an entry and back, type, close.

**Until the Mac has compiled the renderer's part, `interval` says `(handed over)`:** the times at which your program gave frames away, not when they were
shown. `update` and `draw` are right already.

| Line | On the Mac, aim for |
|---|---|
| `interval` p99 | one refresh: 8.3 ms at 120 Hz, 16.7 at 60 |
| `over-16.7ms` | 0 |
| `update` + `draw` p99 | under 4 ms together: these two are yours |
| `layout`, `encode`, `submit` | the toolkit's; send me a walk where one is over 2 ms |
| `allocations` | 0 while something moves; a new screen or typed text may allocate |

On Linux there is no window: only `update`, `draw`, `layout` and `encode` mean anything, and `interval` means nothing.

## 2. The 4 ms rule

One thread does everything, so while `update` or `draw` runs, nothing moves. **Whatever may take over 4 ms leaves the UI thread** and comes back as a message.

- **Never on it:** key derivation, unlock, sealing and opening, network, files, pictures, health checks over the vault, search over thousands of entries, waiting for a lock or a child process.
- **`draw` runs more often than once a frame:** after each message, once more for each wheel step, click or key that a view may answer, and at every refresh while a `v.spring` moves. So work done in `draw` counts several times.
- **Compute in `update`, keep the result in the state, show it in `draw`.** Sorting, filtering, dates and shortened names do not belong in `draw`.
- **Lists:** `v.list` with a `VList` for anything that can pass 50 rows. `v.scroll` declares every row each time.
- **Motion that needs no `draw`:** `Style.transition`, `fade_enter`, and a canvas stroke with a `Drift` (a ring running down) cost almost nothing. Prefer them to `v.spring`. A spinner (`Drift.Spin`) or a filling ring (`Drift.Fill`) with round ends, at rest, whole and with nothing over it, macOS moves without any frame; text inside the ring's hole is fine.

## 3. The Swift app's motion (`apple/Shared/UI` at 3f6bfc16)

`S(d, b)` is `ui.motion.Spring { duration: d, bounce: b }`; put it in `transition: .Curve(..)`, or in a `Token` for `v.spring`.

| Where in the Swift | What moves | Curve |
|---|---|---|
| RootView 19, 33 | a new screen fades in and grows from 0.97; the old one only fades | `S(0.3, 0)`, `fade_enter`, `enter_scale: 0.97` |
| RootView 23, 117 | drop target fades | `S(0.15, 0)` |
| RootView 609 | progress of joining | `eased(.InOut, 0.4)` |
| RootView 634 | a step's row | `S(0.3, 0)` |
| RootView 646, 653 | the step's tick grows from nothing and fades | `S(0.4, 0.45)`, `enter_scale: 0.0` |
| RootView 664 (`popIn`) | a tick or cross, from half size | `S(0.4, 0.45)`, `enter_scale: 0.5` |
| RootView 772 | the brand: fades, comes from the top edge, from 0.96 | with 930, `S(0.3, 0)` |
| RootView 855 | what Get found: from 24 below, from 0.97 about its top | with 928, `S(0.32, 0)`, `enter_dy: 24.0`, `anchor_y: 0.0` |
| RootView 868, 924 | "None found"; the buttons: from 16 below | 928 and 930; `enter_dy: 16.0` |
| RootView 928 | result appears | `S(0.32, 0)` |
| RootView 930 | Get in use | `S(0.3, 0)` |
| RootView 931, 932, 982 | buttons hide; unsynced count; the faint grid | `S(0.25, 0)` |
| RootView 933 | plus button | `S(0.2, 0)` |
| RootView 1256, 1315 | picking one login of several | `eased(.Out, 0.2)` |
| RootView 2138 | sending: the bar | `eased(.Out, 0.25)` |
| RootView 2147 | sending: the rest | `S(0.3, 0)` |
| RootView 2160 | three dots along the line, one round in 1.4 s | each frame; a canvas with `Drift.Slide` comes nearest |
| RootView 2195 | the waiting circle, 1.0 to 1.12 and back | `eased(.InOut, 0.7)` each way |
| RootView 2200 | its badge, scale and fade | with 2147 |
| VaultViews 748 | filter chip | `S(0.2, 0)` |
| VaultViews 880 | folder under a dragged file | `S(0.15, 0)` |
| VaultViews 1560 | pending saves | `S(0.3, 0)` |
| **VaultViews 1689** | **the code's ring steps once a second** and glides for a quarter of it | `eased(.Linear, 0.25)` |
| VaultViews 2403 | a letter's tile opens | `S(0.2, 0.15)` |
| InboxViews 28, 32 | the count's badge, scale and fade | `S(0.2, 0.15)` |
| InboxViews 103 | "Show more" | `S(0.2, 0.15)` |
| Common 408 | **every button:** 0.95 of its size and 0.55 opaque while held | `eased(.Out, 0.06)` down, `eased(.Out, 0.18)` up |
| UnsyncedViews 24; RootView 825, 941, 952 | fades | with the change around them |
| PhotoViews 498, 591; HealthViews 267, 268; ItemViews 411, 423; EmergencyViews 421 | `withAnimation` with no curve | the system's default: **not known yet**, the Mac agent reads it. Until then `S(0.5, 0)`, marked as a guess |

- `snappy`'s bounce of 0.15 is from memory; the Mac agent checks it too.
- **No counterpart:** a leaving view fades but cannot shrink or slide away (RootView 646, 772, 855, 2200; InboxViews 28), and the symbol that turns into a tick (HealthViews 271).
  Fade instead, and propose a row for `visual-differences.md` to the coordinator, or tell me that a screen needs it.
- With "Reduce motion" on, pass `Appearance.motion()` to the window and springs jump by themselves; fades stay.

## 4. Scenes for your screens

`pkg/ui/examples/frames.blood` has the plain ones. In your own package, make the same for each screen, with a made-up vault of 5,000 entries:

1. **Open:** from the screen before, thirty times.
2. **Scroll:** its longest list, 720 points a second, four seconds each way.
3. **Enter and leave:** an entry, turned round half way once in three.
4. **Type:** a character every 60 ms into its search or form.
5. **Tick:** a code running down for ten seconds.
6. **Resize:** from 720 to 880 points wide and back.

On Linux step them as `windowless()` in that file does, and test two things: no allocation once warm, and the count of declared nodes (`Scene.node_count`), which should not grow with the vault. Do not test times.

## 5. Glass

Off until the comparison with Swift is won. The switch, `ui.Backdrops`, is on `vulti/ui-render` and not in the recorder's branch. Until it comes, keep every translucent surface in one function of your theme, so that it is one place to change.
