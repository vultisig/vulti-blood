# Smooth frames, motion and glass in Blood's `ui` (topic render)

2026-12-26. Toolkit: vultisig/blood `vulti/ui-render` at `be42cf28`, from `vulti/ui-all` at `c41212e9`.
Since then merged with `vulti/ui-all` at `dff512b0` (accessibility, secure fields): `cbc360bc`, `pkg/ui` 2,061 of 2,062, the same one failure.
Now at `5f311d57`, with `vulti/ui-all` at `89f942cf`: sections 2a (typing) and 2b (after the first Mac run).
`pkg/ui` 2,108 of 2,109 (the same one), 58 of 58 broken copies caught.
The numbers in sections 1 to 3 are from before the merges.
**The first Mac run (`be42cf28`): smoother than SwiftUI in one scene, level in six, a refresh later to the display.** What was done about the losses
is in 2b and has not run on a Mac. The steps for that are in `reports/handoff/mac/ui/render.md`, 5b.

## Outcome

- **The work before the display is small.** 0.07 ms a frame for a list of 10,000 rows, 0.1 ms for a sliding page, no heap
  allocation once warm (one core of a 2.1 GHz Xeon, no window). At 120 Hz a frame has 8.3 ms.
- **So lost frames, if any, come from the hand-over to the display.** Reading found six causes there; five are changed.
- **A recorder and a benchmark exist**, with a SwiftUI twin.
- **Motion:** the app's springs were there; its easing curves and scaled entrances were missing and are added.
- **Glass:** the toolkit already draws one on the Mac. Added: one switch, the system's settings, a cheaper blur.

## 1. How a frame is made on the Mac, and where one is lost

Lines are of `c41212e9`, under `pkg/ui/`.

| Step | Where |
|---|---|
| One thread does it all: AppKit's events, the app's `update` and `draw`, layout, encoding, the wait for a drawable | `app/runner.blood:2708` on, `mac/shell_mac.m:3078` |
| `CADisplayLink` of the window, 80 to 120 Hz, on the main run loop; paused when nothing moves | `mac/shell_mac.m:2693`, `:944` |
| A tick is queued with its target time, and motion is sampled at that time | `mac/shell_mac.m:2213`, `:408` |
| Three drawables, three frames in flight; the drawable is asked for as late as possible | `mac/metal_mac.m:5362`, `:6446` |
| Every frame draws the whole window again. No damage tracking | `mac/metal_mac.m:5613` on |
| Shaped lines and glyphs are cached; new glyphs are rationed over several frames | `mac/metal_mac.m:1030`, `:2653` |
| Lists: only visible rows are declared (`VList`), but every scroll step runs `draw` | `slab/fenwick.blood:231`, `view.blood:742` |

| # | Cause | Changed? |
|---|---|---|
| 1 | Input is presented at once and the tick presents too, so a refresh can get two frames. The third drawable runs out and `nextDrawable` blocks the only thread | **yes** |
| 2 | A frame for input is sampled at "now", one for a tick at its target; a late tick falls back to "now". Motion steps unevenly though no frame is late | **yes** |
| 3 | A window showing a list was not redrawn while its edge was dragged or a menu was open (`window/shell.blood:471`). The vault is such a window | **yes, in part** |
| 4 | A slow `update` stops all motion until it returns | no, see below |
| 5 | Two open windows woke the program every 16 ms at rest (`app/runner.blood:1244`) | **yes** |
| 6 | Switching the display link off drew the whole window once more | **yes** |

## 2. What changed

- **One frame for each refresh** (`session/pacing.blood`, macOS, `ui.app` only). While the link runs, work waits for the next tick,
  at most 35 ms. The first frame after rest is presented at once, so a click does not wait. During a scroll the link runs on for
  100 ms after each frame.
- **Even sampling.** A late frame is sampled at the next refresh that has not passed.
- **Lists in a live resize** are laid out at each size and drawn anew at the end. Rows beyond those already realized stay blank until then.
- **`Shell.each_frame(msg)`** gives `update` one message a refresh; `Shell.frame` ran the loop as fast as it could.

Before and after, as far as Linux can tell:

| | Before | After | What it is |
|---|---:|---:|---|
| Thread blocked waiting for a drawable, 2 s | over 100 ms | 0 | a model of a 120 Hz display with three drawables, input every 7 ms; a test, not a measurement |
| Largest uneven step in the same model | over 1 ms | 0 | the same |
| Longest sleep with two windows at rest | 16 ms | 60 s | from the runner's own wait |
| Texels blurred for a 180 x 36 capsule, 860 x 660 window | 851,400 | 48,694 | computed by the function the renderer calls |

**On the Mac the same program gives before and after:** `ui-frames --at-once` against `ui-frames`.

**Not done**

- **Slow callbacks (4).** Motion would need its own thread, and AppKit calls would have to be sent back. SwiftUI's main thread has the
  same limit for most of its motion. The app should keep anything over some 4 ms off the UI thread; the recorder's `update` column shows it.
- **Real redraws of a list during a drag (3).** `draw` cannot be called from inside AppKit's own loop. It needs a second stack or thread.
- **Damage tracking.** The CPU side costs 0.07 ms; whether the GPU side matters is for the Mac to say.
- `ui.run` is not paced and still wakes every 16 ms. The app uses `ui.app`.

## 2a. Typing

macOS now hands Blood one key a turn, because each key may move the focus and the next one may be a secret. So the pacing had to change:
**a key's work is done in its own turn; only its frame waits for the tick.** That costs no time on screen: the frame before it already has this
refresh. The host learns the focus from the step, before the next key is read. Pointer moves, scrolls, files dragged over and other threads'
wakes still wait for the tick with their work.

300 letters that are all there at once (autotype by a password manager, a text expander), through the real `Runner`:

| | Turns | Frames | Time | Of that waiting for a drawable |
|---|---:|---:|---:|---:|
| paced, plain or secret field | 301 | 13 | 90 ms | 0 |
| not paced, plain or secret field | 301 | 300 | 2,481 ms | 2,391 ms |

**The model** (`app/typing_tests.blood`): a clock of its own; each turn of the loop costs 0.3 ms; the display takes one frame every 8.333 ms, in order; a frame's
drawable is free when the next one replaces it; a fourth frame waits for that. No GPU, no window server, no AppKit. Only the work is measured: 14 us a letter in a plain
field and 24 us in a secret one, release build, a form of one field. So 4 and 7 ms for the 300, without AppKit and Metal.

- A key held down, 30 ms apart: each repeat is shown at the next tick at the latest, no drawable waited for.
- A letter that moves the focus into a secret field: the host knows before the next key, though no frame was shown.
- Cmd+V is one event and is not concerned.
- **A drag** whose moves wait behind the press until the next poll: 61 frames in half a second, none waited for, the pointer's place at most 2.5 ms old,
  the first frame 0.6 ms after the press. The same numbers without that wait: moves wait for the tick anyway.
- **Selecting with the mouse** in a field of 60 letters, plain or secret, 4 points a report: 62 frames in half a second, none waited for, the same ages as the drag.
- **A scroll while letters are typed:** a trackpad event every 2 ms and a letter every 30 ms for half a second: 61 frames, one a refresh, none waited for,
  all 250 scroll events and 17 letters taken in, each letter in its own turn.
- **Found by these tests:** three frames handed over within one refresh, as when a scroll begins, stayed queued for the whole stream, and each frame after
  them waited a refresh for a drawable. Now a tick passes unused while the display has yet to take a frame.
- Not shown here: AppKit's own cost for each key (event queue, input method), which the Mac probe times.

**Too slow for 300 letters on the Mac** (derived from the above, not measured): 0.3 s, 1 ms a letter, is good; over 0.6 s wants a look; near
2.5 s at 120 Hz or 5 s at 60 Hz means a frame is handed over for each letter, and the pacing is broken. The judge is SwiftUI's own time for the
same 300 letters on the same Mac: Blood must not take longer.

**The secret editor at 100,000 bytes** (release build, no display; asked by the secure topic): 13.3 ms a key, 10.9 ms with the runs joined as on macOS. By instructions,
some 45 % is `secret_grid`, run twice a key (`draw` that takes the change, `draw` that shows it), and 35 % `secret_redot`, most of it `field_single_line` checking dots the toolkit
made itself. Keeping the grid by text revision and columns, and not checking the dots, would take away more than half. A private key of 3,000 bytes costs some 0.4 ms by the same rate.
The secure topic has since mended both (`99d90ee5`): 0.5 ms a key by its own measurement.

## 2b. After the first Mac run (`reports/handoff/mac/ui/render-mac.md`, toolkit `be42cf28`)

What was lost there, why, and what is done. **None of the mends has run on a Mac yet**; the "expected" column is a forecast to be checked, not a result.

| Lost | Cause | Certain? | Mend | Expected |
|---|---|---|---|---|
| Hand-over to display 32.1 ms, Swift 24.5 | One frame too many in the display's queue, and with one more each refresh it never leaves. Three of 54 runs had 24.4 ms with a hand-over of 0.17 ms in place of 0.8: no wait for a drawable | The numbers fit; the queue itself was not seen | `ui_queue_drain.h`: the host learns how many refreshes a frame needs, and lets one tick pass when they grow or a drawable has to be waited for. After two ticks in vain it takes the longer way for the best there is. Before it, `session/pacing.blood` no longer fills the queue itself | 24.4 ms in every scene |
| Window server 40 % in `type`, Swift 7 | The scene asks for a message each refresh, and each message made a frame, though nothing had changed | Yes, by the code | The host compares each frame with the one shown and does not hand over the same again (`ui_frame_same.h`) | 7 to 10 %: 17 frames a second in place of 120 |
| `ring`: CPU 9.2 % against 6.1, window server 39 against 27 | The whole window is sent for a ring that moves 3.4 points a second, 0.06 pixel a refresh. SwiftUI sends a layer of 32 points | Yes | `Drift.Fill` moves in eighths of a pixel, so most frames are the one before and are not sent | some 53 frames a second in place of 120: 4 to 5 % and 17 % |
| After 50 ms in `update` one frame at the old time, then a jump | The clock was read before `update` and not after it | Yes | Read again before the step when 4 ms or more have passed | no judder over 8.3 ms in `busy` |
| 355 MB while drawing, bare Metal 203, SwiftUI 19 | Driver memory that comes with the first frame and goes five seconds after the last. 170 MB of it any Metal window has. What of Blood's asks for the other 141 is **not known** | No | None yet: the system topic's probe `mac/ui-probes/system/parts.sh` (queue entry 23) makes the parts one by one | - |

- **Never skipped, so always drawn:** a frame with a shown secret (its text must not be worked into a number that is kept), with a texture bound from outside, with an overlay
  above native views, in a resize, or after an image, face, shader or late glyph changed.
- **Fast motion still sends the whole window:** a list or a slide changes most of it anyway, and there Blood's window-server load was the lower one (39 against 46 %).
- **A spinner** (unlocking, syncing) sent the whole window 120 times a second and kept the memory of a drawing window for as long as the app waits. macOS now turns it by itself: an arc in
  a small layer of its own (`window/spins.blood`, `UI_SYS_SPINS`), and the app draws no frame at all. Only when every moving stroke of the page is such a spinner, whole, with nothing over
  it, and where it was in the frame before; else Blood draws it as until now, at the same angle. What counts as over it is asked the safe way round: everything but a box known to be empty. The views are made again when the zoom or the display changes. In the model: 0 frames in place of 36 in 0.3 s. A second Metal layer the size of the change
  would have kept the app awake and the memory in use. Not in a picture the app takes of itself. Other small fast motion still sends the whole window: in Vulti the dots that run along the wire while a vault is shared (`share_wire`, `Drift.Slide`).
- **Memory:** even with the 141 MB gone, a window that draws with Metal holds some 200 MB meanwhile. AppKit and SwiftUI do not, as the window server draws for them. Fewer
  frames mean less often, not less.
- **At rest, 49 MB against an empty SwiftUI window's 19.** By the Mac's two summaries the 30 MB are: 12.3 the window's own picture, which AppKit has in the window server
  (not a saving, another account); 7.1 the glyph atlases and what the driver keeps; some 5 more heap; 4 other unmapped memory; 2.3 accelerator buffers. Heap and unmapped were read while drawing.
  The atlases (2048 x 2048 and 1024 x 1024 from the start) could begin smaller, for some 6 MB. Not done.
- **The recorder** counted every frame of `resize` as lost: Metal names no time for a frame presented with the window's transaction. Those now have no time, and the hand-over is used.
- **Curves:** SwiftUI's default measures as `Spring { duration: 0.5, bounce: 0 }`, as assumed.

## 2c. After the second Mac run (`reports/handoff/mac/ui/render-mac-2.md`, toolkit `5f311d57`)

Latency (24.3 to 24.9 ms) and the window server in `type` (9.1 %) are closed. New faults and their mends, **none run on a Mac yet**; "expected" is a forecast.

| Fault | Cause | Certain? | Mend | Expected |
|---|---|---|---|---|
| `shell_mac.m` does not compile | Two QuartzCore imports missing | Yes | Added | compiles |
| At the first spinner hand-over of a process Blood's last arc stays, still, under the one macOS turns (8 of 32) | The frame without the arc went with the window's transaction and overtook one still queued with `presentDrawable`; nothing was drawn after it | Read only | Two steps: the host is told, Blood draws the arc beside it for 12 frames, then a frame without it follows **in the same queue**. And after every frame in the window's transaction one more follows in the queue, for slots of native views too | 0 of 60 |
| `push`: the second frame after a pause a refresh late (4 / 6 / 6) | After more than some 60 ms without a new picture the display takes its time. Pauses of 5 held-back frames were fine, those of 9 and more were not; never holding back had 1 / 0 / 0 | By the numbers; what in macOS does it is not known | `UiFrameHold` in `ui_frame_same.h`: after a motion (8 pictures that change in a row), or when frames begin, the same picture is handed over again for 0.8 s | 0 or 1 |
| `ring`: some 60 pictures a second, Swift 120 | The steps of an eighth of a pixel. Without them it would still be some 68: the 16 bits of a stroke's window end tell no more | Yes, by the numbers | macOS moves the ring, as it does the spinner (`strokeEnd` of a small layer), over a still track and with text in its hole. Where Blood draws it, it moves by an angle of 32 bits, a new picture each refresh | 120 a second, the app near 0 %, the window server about as for `spin` (22 %; Swift 22.8) |

- **The price of the third:** 0.8 s of whole pictures after a motion if something keeps the display link running then. In an app nothing usually does: the link stops 0.1 s after the last frame.
  A pause longer than 0.8 s with the link running can still make one frame late, and so can the first motion after a rest: that is the display's, and Swift's 10 / 6 / 10 are of the same kind if the cause is right.
- **A ring that Blood must draw** (something lies over it, it slides, a butt cap) costs what it did before the steps: 8.3 % and 36 % in `ring`, more than Swift. None in Vulti today.
- **Still open, against Swift:** `spin` 22.4 % window server against 8.6, as macOS shows 120 pictures a second there and Swift's own spinner 30. A cap of 60 on that one animation would about halve it
  and still be twice as smooth; not done. Its 218.5 MB: a frame a second keeps the driver's memory. `--at-once` typing 2.5 s: the mode without pacing, which `ui.app.run` does not use.

- **Checked on Linux at `0c65b09f`:** `pkg/ui` 2,124 of 2,125 (the one needs clang 19's `#embed`), 71 of 71 broken copies caught, `system_mac.inc` type-checks against stubs. Nothing was compiled by Apple.

## 2d. After the third Mac run (`reports/handoff/mac/ui/render-mac-3.md`, toolkit `0c65b09f`)

The four mends of 2c hold on the Mac. What was left, and the second step on top; **none of it has run on a Mac**, "expected" is a forecast.

| Left | Cause | Certain? | Mend | Expected |
|---|---|---|---|---|
| Two arcs in a window that others cover as the spinner starts (8 of 8; not visible on the display) | A covered window gets no ticks, so the frames beside never end | Yes, by the code, and the model shows it | When no tick came for 0.1 s, one frame without the arc is drawn all the same | 0 |
| At the hand-over Blood's arc lags 5.9 degrees, then jumps | A frame is drawn for the refresh after its tick and shown two later: 16.7 ms, 5.3 degrees at 5.5 rad/s | The numbers fit | macOS's arc starts as much later as Blood's frames are late | under 1.5 degrees |
| Memory: 362 MB in `ring`, 226 in `spin`, Swift 18 | 173 MB comes with any drawing Metal window, 130 with the copy pass for new glyphs | Measured by the system probe | Where the CPU and the GPU share memory, the CPU writes new glyphs into the atlas; no staging, no pass | `ring` about 230; `spin`, which has no new glyphs, unchanged |
| `spin`: window server 19.8 %, Swift 7.2 | By the three measured rates each picture costs about the same: some 2.7 % and 0.14 a picture | A line through three points | Spinners capped at 60 a second, as the Mac tried | 13 %; still twice Swift's 30 pictures |

- **Not closed against Swift:** the 173 MB of any Metal window while it draws, and for 1 to 1.5 s after. Only fewer frames help. And a spinner smoother than Swift's costs more than Swift's: level cost would be 30 a second.
- **Still a copy pass:** when file icons or pictures come into their atlas, for a second or so.
- **The first frame after a rest, 16 to 20 ms:** the cause is not known. The system probe now prints where the time goes; the mend waits for that.

## 2e. Blood against SwiftUI, by the Mac's figures (third run; second run where marked 2)

**What a refresh costs the app.** Processor time a second divided by 120, worked out here from the CPU figures:

| | App, % | ms a refresh | Window server, % |
|---|---|---|---|
| `type`, Blood / Swift | 4.9 / 10.8 | 0.41 / 0.90 | 5.9 / 5.8 |
| `push`, Blood / Swift | 10.9 / 26.1 | 0.91 / 2.18 | 21.4 / 31.9 |

Both scenes ask the app for a message at every refresh. In `type` most of the 0.41 ms is that message and a frame that turns out the same and is not handed over (546 of 660); a real app does not ask.

**Where Swift is still better, or may be:**

| | Blood | Swift | State |
|---|---|---|---|
| Memory while drawing: `ring` / `spin` | 362 / 226 MB | 17.4 / 17.7 | Second step: about 230 / 226 expected. The 173 MB of any drawing Metal window stay |
| Memory at rest (first run) | 49 MB | 19 | Smaller atlases at the start: some 6 MB. Not done |
| Spinner, window server | 19.8 % | 7.2 | Second step: about 13 at 60 pictures a second against 30. Decided so |
| First frame after a rest | 16 to 20 ms in the system probe, bare Metal | not measured | Cause open; the probe's split times decide |
| `list1000`, late frames in three runs of 660 | 0 / 1 / 1 | 0 / 0 / 0 | One frame; by Instruments (2) 6 / 3 / 3 against 4 / 3 / 5, where 3 is the method's floor. No clear loss |
| `type`, window server | 5.9 % | 5.8 | Level |
| A spinner or ring with something over it, or beside other motion | drawn by Blood: 8 % and 35 % (2) | macOS's | No case known in Vulti, but not searched on a Mac |
| The dots on the wire while a vault is shared (`share_wire`) | whole window at every refresh, not measured | not measured | Can be given to macOS like the ring, if wanted |

**Where Blood is level or better:** latency 24.4 against 24.5 ms; late frames in `push` 0 to 1 against 10 to 13 and in `busy` 0 against 6; the app's CPU in every scene measured; `ring` 120 pictures a second for both.
`resize` has late hand-overs (119 to 128) by the program's own times, but by Instruments (2) 2 / 2 / 7 gaps against 15 / 3 / 16.

**Never measured, so no claim:** energy, a 60 Hz or an external display, an older Mac, an iPhone, the real apps, CPU in `glass`, `solid`, `resize` and `busy`.

## 2f. Third step: fewer frames for the 173 MB

**None of it has run on a Mac.** The driver's 173 MB stay while frames follow and go 1 to 1.5 s after the last one, so every frame that shows nothing new costs memory.

- **What runs along a wire** (`Drift.Slide`) is moved by macOS too: a stroke that turns, fills up, or runs along an arc, a line or a curve is one kind of message (`UiSysSpin`). Screens need no other call. Same conditions as for the
  ring: round ends, no feather or dashes, at rest, nothing over it.
- **A fault found with it:** `Drift.Slide` ignored `s0`, so the three dots of `share_wire` ran on top of one another. They now begin where each says.
- **A shown secret** made every frame go out, changed or not, because its text must not be worked into a number that is kept. Blood now tells the host whether the shown secrets are the last frame's, by which they are and
  how often they changed (`SecretText.rev`); the host compares the rest without them.
- **One frame a second with nothing new** was always sent: after a rest the display was kept awake for motion that did not come. Now only a frame that changes something does that.
- **Glyph atlases** begin at 1 MB each in place of 4 and grow between frames, where the CPU writes them: 6 MB less at rest, 3 in a window without emoji. More new letters in one frame than there is room for go into textures
  of their own, as before when the atlas was full.
- The code's countdown and the caret are the system topic's.
- **Checked on Linux at `6b9e8120`:** `pkg/ui` 2,156 of 2,157 (the one needs clang 19's `#embed`), 83 of 83 broken copies caught, `system_mac.inc` type-checks against stubs.

## 2g. The first frame after a rest, and the 178 MB (from `system-mac-4/parts-upload.txt`, bare Metal)

- **New glyphs written by the CPU:** measured at +4.0 MB, a render pass at +0.8, the copy pass at +128.2. The 4.0 are the probe's second atlas (2048 x 2048 in one byte); in Blood it takes the place of the old one and begins at 1 MB.
  So the render pass saves nothing more, and it would cost a pass and a pipeline. Not worth it.
- **The first frame after a rest:** 11.5 to 14.0 ms in place of 1.4, whatever way glyphs come, but for the copy pass (up to 19.5, and 4 to 8 ms of GPU), which the third step removes. 10 to 12 ms are the kernel's; the app's own
  thread has 0.4 ms. The driver fetches its 178 MB again then. That both are one thing is likely (they always come together), not proven.
- **What a person may see** is at most one refresh, 8.3 ms, on the first letter after a pause of more than a second. Whether it is there at all, and whether Swift has it, was **not measured**: a frame has some 24 ms from hand-over to
  display, and how much of that may be spent is not known.
- **Not proposed: keeping the queue warm.** It means a pass at least once a second, and so the 178 MB for as long as the app is open. It buys at most 8 ms with the very memory we want to be rid of.
- **Proposed: find what the 178 MB depend on**, as less of it should mean less memory and a quicker wake at once. To try in the probe, one at a time: a queue for three command buffers in place of the usual 64
  (`newCommandQueueWithMaxCommandBufferCount:`; Blood never has more than three under way); a drawable of a quarter of the size; one drawable size for the whole run against none (an offscreen texture); `framebufferOnly`; two drawables in place of three.
- **And measure the effect itself:** the scene `pause` in both benchmark programs (`render.md` of the handoff, 5d, point 11).
- **One list with the system probe:** `parts .. floor` asks the first, second and fourth of these already; two drawables changed nothing before.

## 2h. The 173 MB are the queue's: do not drop it, send no needless frame

From the Mac's `parts .. floor`, as told by the coordinator (the raw file was not on main when this was written): an empty pass 173.1 MB; a picture of 64 x 64 and room for 2 command buffers no less; frames without any pass 0.0; the queue
dropped after each frame, one a second, 1.7 MB in place of 172.1, at 14.5 ms a frame (12.6 the kernel's) in place of 1.4.

**Dropping the queue after N seconds at rest gains next to nothing**, as the driver lets go by itself 1 to 1.5 s after the last frame (`system-mac-3.md`), and the frame after that pays the same 12 ms either way:

| Dropped | Gained | Paid |
|---|---|---|
| after 1.5 s or more | nothing: it is gone already | nothing |
| after 0.5 s | up to a second of 173 MB after each burst of frames | 12 ms on each frame that comes 0.5 to 1.5 s after another: letters typed slowly, steps through a list by key |
| after each frame | 171 MB while frames come one a second | 13 ms on every one, and the first letters of every word |

So the only case it helps is a page that sends a frame every second or so though nobody touches it. That is better mended by not sending them, which costs no time at all: the spinner, a running ring, the dots of the wire and the seconds left of a
code are macOS's now, and a tick that changes nothing is not handed over, with a secret on the page too.

**Proposed in its place, a measure for the real app:** `BLOOD_UI_FRAMES=/tmp/x.csv`, one minute with a login and its code open and nobody at the Mac. Wanted: frames that are not `unchanged` only when the code itself changes, so 2 or 3, and
memory as at rest in between. Every other frame in that file is a fault to find. If one turns up that cannot be avoided, dropping the queue for that page alone is worth another look.

## 3. The recorder

`BLOOD_UI_FRAMES=<file>` before any `ui` program; `ui-frames --read <file>` sums it up. For each frame: time in input and `update`,
`draw`, layout, encoding, hand-over; allocations; on macOS also when the display showed it and the GPU's time.

- Counted: gaps while something moves, and gaps up to 50 ms while a hand scrolls. A pause is not a slow frame.
- "Over 8.3" means over 8.833 ms and "over 16.7" over 17.167 ms: refreshes are 8.333 ms apart and time stamps vary.
- `judder` is how far a step of the motion was from the step on the display.
- Off it costs a branch for each hook. **A stripped Linux program grows by 11 KB** for everything on this branch (`ui.checklist`, 931,760 to 942,416 bytes).
- It writes times only: no text, no field contents.

Windowless on Linux, `ui-frames --windowless`, milliseconds of work a frame (median, 99th percentile, longest).
**Not the Mac:** fixed-width text, no glyphs, no GPU; "interval" means nothing there.

| Scene | Work | Scene | Work |
|---|---|---|---|
| list, 1,000 rows | 0.069 0.127 0.212 | typing | 0.061 0.075 0.075 |
| list, 10,000 rows | 0.066 0.113 0.131 | resize | 0.058 0.098 0.115 |
| wheel, 1,000 rows | 0.072 0.126 0.169 | ring | 0.002 0.003 0.017 |
| page slides over the list | 0.099 0.151 0.234 | list under glass | 0.070 0.120 0.148 |

The Linux window could not be run: its GPU library and headers are not installed here, and I downloaded nothing for it.

**What a whole frame costs with real text and the Mac's renderer cannot be known before the Mac.** Those figures leave out CoreText, the glyph atlas and Metal,
which exist only there, and there is no stand-in for Metal here. Blood's Linux renderer would answer another question (HarfBuzz and a software Vulkan), and it needs headers and a
GPU library that are not installed. What the source does say (`mac/metal_mac.m`):

- Lines already shaped and glyphs already in the atlas are reused, so steady scrolling shapes only the rows that come in.
- **New glyphs may take up to 4 ms of one frame** (`GLYPH_RASTER_BUDGET_NS`, line 61 at `c41212e9`), half of a refresh at 120 Hz; the rest wait for the next. The first frame of a screen with a new
  size or weight is the one to watch.
- On the Mac the recorder's `submit` column holds all of this, and `BLOOD_UI_METAL_TRACE=1` splits it (`glyph_us`, `drawable_us`, `encode_commit_us`).

## 4. Motion

Blood's `Spring { duration, bounce }` is mapped as SwiftUI's, by the toolkit's own note (`motion/motion.blood`): `smooth(d)` is `{d, 0}`, `spring(response r, dampingFraction z)`
is `{r, 1 - z}`. A target changed midway keeps position and speed (tested at 39 moments for three of the app's curves).

The app's curves, `apple/Shared/UI` at 3f6bfc16:

| Swift | Where | Blood |
|---|---|---|
| `.smooth` 0.15, 0.2, 0.25, 0.3, 0.32 | RootView 33, 117, 634, 928 to 933, 982, 2147; VaultViews 748, 880, 1560 | `Spring { duration, bounce: 0.0 }` |
| `.spring(response: 0.4, dampingFraction: 0.55)` | RootView 653, 664 | `Spring { duration: 0.4, bounce: 0.45 }` |
| `.snappy(duration: 0.2)` | VaultViews 2403; InboxViews 32, 103 | `Spring { duration: 0.2, bounce: 0.15 }`; 0.15 is from memory |
| `.easeOut` 0.06, 0.18, 0.2, 0.25 | Common 408; RootView 1256, 1315, 2138 | **new:** `ui.motion.eased(.Out, 0.2)` |
| `.easeInOut` 0.4, 0.7 | RootView 609, 2195 | **new:** `.InOut` |
| `.linear` 0.25, the code's ring once a second | VaultViews 1689 | **new:** `.Linear` |
| `withAnimation {}` with no curve | PhotoViews 498, 591; HealthViews 267; ItemViews 411, 423; EmergencyViews 421 | the system's default, a spring; its numbers are for the Mac to read |
| insertion `.scale(0.97)`, `.scale(0.96)`, `.scale` | RootView 19, 646, 772, 855, 2200; InboxViews 28 | **new:** `Style.enter_scale` |
| `.offset(y:)`, `.opacity` | RootView 855, 868, 924 | `enter_dy`, `fade_enter`, `fade_exit` |

- The Béziers of the three easings are Core Animation's, from memory. Leaving nodes fade but do not shrink or slide: a gap.
- `.contentTransition(.symbolEffect(.replace))` (HealthViews 271) has no counterpart.

## 5. Glass

**What the Swift app has:** no `glassEffect`, no `NSVisualEffectView`. `.ultraThinMaterial` six times in `Shared/UI` (ImportViews 287; RootView 201, 359;
ItemViews 636; EmergencyViews 415, 448) and once in the iPhone scanner; `.regularMaterial` once (VaultViews 853). **Those small surfaces are parity; the rest is bonus.**
Whether macOS gives the app's own bars and sheets glass by itself is for the Mac agent to look at.

| | Apple's, a hosted system view | Blood's own, in the renderer |
|---|---|---|
| State | behind the whole window: in upstream (`Window.set_glass`). For one surface: not built | in upstream: live blur of the page, bent at the rim, sheen, highlights |
| Look | the real one | an imitation. The tint does not adapt to what is behind it |
| What it can blur | what lies behind it. Blood's page is one Metal layer, so glass over a list needs the page and what is on the glass in two layers | the page under any overlay, up to 8 surfaces |
| Reduced transparency, contrast | by itself | now handled in one place |
| Other systems | macOS only | macOS; elsewhere a dense tint |
| Cost | not measured | not measured on a GPU; the blur is now the size of the surface |
| What it would still take | two layers kept in step with a native view for each surface; the overlay layer for hosted views is a start | tint that adapts: a shader change, and the compiled shader library can only be rebuilt on a Mac |

**Built: Blood's own,** the cheaper. `ui.Backdrops` is the one switch: `glass: false` gives the materials the Swift app has, `true` glass everywhere, and reduced
transparency makes every surface solid. A screen names a surface `.Solid`, `.Thin` or `.Regular`. The tints (0.55 and 0.72) are guesses until compared with the reference pictures.

I recommend leaving glass off until the comparison with Swift is won, then judging it by the `glass` scene against `solid`.

## 6. The memory question

My reading does not explain the 184 MB outside Metal's count. The renderer's textures, buffers and three drawables are all counted by Metal.
`reports/handoff/mac/ui/system.md`, step 4, stays the way to find out.

## 7. Checks

- **`pkg/ui`, whole: 2,018 of 2,019.** The one failure, "C23 embeds the shader sources", needs clang 19 or later (`#embed`) and fails on the base too. The tests ask for a program named
  `clang-23`; I gave them clang 18 under that name. Without it the base fails 32 here, all for that reason.
- **Broken copies: 28 of 28 caught** (`mac/ui-probes/render/broken.py`), six of them run on the last commit, the others one or two commits before it. One was missed at first, and its test was mended.
- `system_mac.inc` type-checks against the system session's hand-written stubs. `metal_mac.m` and `shell_mac.m` were not compiled at all.
- Three pins on the size of `Style` were raised from 456 to 464 bytes for the new fields.
- `SwiftFrames.swift` was never compiled.

## 8. For the merge

- **The event loop changed:** `app/runner.blood` (`advance_step`, `compute_wait_ms`, `present_slot`, `poll_and_begin_route`), macOS only. `Runner.set_paced(false)` gives the old behaviour.
- New keys in `ui_system.h`: 10, 11, 19, 20. New present flag: 0x20.
- Upstream dev (`edc62cdc`) has none of this; it removed `ui.Metrics`, which I did not use. Drafts: `reports/fork/upstream-issues-ui/render-1` to `render-4`.
