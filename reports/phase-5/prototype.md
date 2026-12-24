# Real Vulti screens drawn by Blood's `ui`: a prototype

24 December 2026. Blood 0.0.22, macOS on Apple silicon, a Retina screen.
Code: `blood/ui_proto/`. Nothing is committed. It is not something to ship.

## Answer

**The screens can be drawn well. Do not move the shipping Mac app to this
route yet.** Unlock, list, detail, generator and health all run on the
modules already ported, look like Vulti, and are fast. What holds the route
back is around the drawing:

1. **Accessibility is thinner than SwiftUI gives for free**, and the native
   passphrase field is read after everything else on its screen. No person
   has tried VoiceOver yet.
2. **About 400 MB of memory while a one-time code ticks** (65 to 75 MB when
   nothing moves). Not explained.
3. **Every gap on the Mac needs our own AppKit code**, and one part of
   `ui`'s main loop had to be copied to place the native field.
4. **A shown password cannot be wiped** from `ui`'s buffers.
5. It does not save code (see Lines).

If the aim is one set of screens for Mac, Windows and Linux, this is worth
following; the Mac alone gives no reason to leave SwiftUI. Before going
further: a person's VoiceOver walk, and an explanation of the memory.

## What works

| Screen | Works | Missing, or not as the app |
|---|---|---|
| Unlock | Native secure field, Return and button, message when empty, wiped passphrase, "Prototype: synthetic vault" | No shake, only the message. No Touch ID, no vault name |
| List | Sidebar (All, Recent, 2FA, kinds, folders, labels) with counts; 5,000 rows; letter headings that stay on top; five sorts; search as you type; empty state; arrows, Return, Escape, Cmd+F; native right-click menu | The app has no sidebar: it uses a pill, letter tiles and a page per site. Here each login is its own row. No folding groups, sharing marks, pending saves, swipe actions or file drop |
| Detail | Login, card, ID, Wi-Fi and note fields; reveal; site through `login_page`; live code and ring; strength line; copy with a tick; second window on an entry | No editing, history, usage, label menu, sharing, photos, Wi-Fi QR |
| Generator | 2 to 5 words, numbers, special character, regenerate, copy, strength line | No character mode: `genpass` has none, nor does the app |
| Health | Reused, weak and to-change counts; the logins under each issue | No breach check (network), agent steps or change-password button |
| Menus | File, Edit, View, Vault; Cmd+L locks; status item with Lock | The status item was not seen by a person. macOS adds some Edit items twice |

Light and dark: `ui` does not read the system setting. The shim does, and
tells Blood when it changes. Both looks were checked in frames.

Resizing, a hidden sidebar and small windows work. Text that is too long is
cut with an ellipsis by our own code (`look.blood`, `fit`).

**Scripts.** Chinese, Japanese, Korean, Hebrew, Arabic, Greek, Cyrillic,
accents and emoji were drawn correctly in every frame looked at; no missing
glyphs. An address that starts in Hebrew or Arabic is laid out right to left,
so its domain comes first (`example@name`). That is the Unicode default; it
was not compared with SwiftUI. A right-to-left name also
pulled the text after it out of order until we wrapped it in isolate marks.

Small frames are in `blood/ui_proto/shots/`. They are drawn by the program
itself, so the native field is not in them: the grey box is what is under it.

## Lines

Not blank, not comment. The apps' numbers are for the same screens but
**with the features listed as missing above**, so they are not like for like.

| | Blood | SwiftUI | Compose |
|---|--:|--:|--:|
| Unlock | 15 | 57 | 18 |
| List | 157 | 651 | 460 |
| Detail | 121 | 444 | 282 |
| Generator and health | 103 | 392, health only | 167 |
| Shared look | 109 | 139 | 354 |
| Menus | in the glue | 60 | 22 |
| Screen state and actions | 361 | in the views and model | in the views and model |
| **Screens** | **866** | **1,743** | **1,303** |
| Glue in Blood: main loop, menus, shim types | 326 | | |
| Native shim, Objective-C | 253 | | |
| **All that a real app would need** | **1,445** | **1,743** | **1,303** |

Beside that: 216 lines of test hooks, 191 of synthetic vault, 91 of tests.
Blood's lines are longer (53 of 1,370 are over 120 characters). Given the
missing features, Blood's screens would end up about as long as the others.

Files counted (in `worktrees/harden-apps`), by declaration:

- SwiftUI: `VaultViews.swift` 9-753, 771-794, 1025-1163, 1193-1211,
  1260-1282, 1690-1758; `RootView.swift` 665-733; `ItemViews.swift` 15-40,
  687-836, 897-955; `HealthViews.swift` 8-96, 117-474; `Common.swift` 11-46,
  240-268, 285-327, 419-447, 522-574; `VultiMacApp.swift` 5-84. The
  generator is inside `EntryForm` and is not counted.
- Compose: `Vault.kt` 130-203, 211-431, 524-592, 664-777, 791-801, 870-976,
  1030-1132; `LongList.kt` 63-136; `Locked.kt` 793-816; `Forms.kt` 268-293;
  `Health.kt` 47-213; `Common.kt` 126-340, 342-453, 454-537; `Theme.kt`;
  `App.kt` 399-428.

## Speed and size

The Mac was busy with other work (load 8 to 147), so these are upper bounds.
"Drawn" means the frame was handed to the graphics card; `ui` does not report
when it is on the glass, nor scroll frame times.

| | Blood prototype | SwiftUI | Compose |
|---|--:|--:|--:|
| Start to first frame | 118 to 218 ms; 560 to 1,086 on some first starts | not measured | not measured |
| Unlock to a drawn list, making the 5,000 entries included | 23 to 38 ms | not measured | not measured |
| Key to redrawn list, 50 keys, 5 runs | median 1.4 to 1.5, worst 4.4 ms | 3.6 ms for the search "bank" alone, no drawing (`slice.md`) | not measured |
| Wheel to redrawn list, 100 steps | median 0.9 to 1.0; worst 2.4 ms, one early run 11.1 | not measured | not measured |
| Footprint, still | 65 to 76 MB | not measured | not measured |
| Footprint, just after a change | 380 to 400 MB, falls within 4 s | | |
| Footprint, code ticking | about 400 MB, does not fall | | |
| Processor when still | 0.01 to 0.4% of a core | not measured | not measured |
| Processor, code ticking | 0.1 to 1.4% of a core, 8 to 22 frames in 8 s | not measured | not measured |
| Program | 2.30 MB | not measured | not measured |

The real apps were not launched, as asked, so there is no honest speed
comparison with them. Most of the high memory is graphics memory (`vmmap`:
"owned unmapped (graphics)", 273 MB). Why it stays was not found.

## Accessibility

Read inside the program from the objects `ui` gives AppKit, and once from
outside. What VoiceOver says was not heard. SwiftUI's side is from its source.

| What | Blood | SwiftUI |
|---|---|---|
| Passphrase field | Reachable, secure, but **after** the button and the note: it sits beside Blood's tree, not in it | In its place |
| Row | A row whose value is "title, username, one-time code". We had to write that text | A link, read from its texts |
| Row's right-click menu | **No accessibility action for it**: only reached by a real right-click | `contextMenu` is offered to VoiceOver |
| Headings | Plain text: no heading role. The one that stays on top is text inside text | Section headers |
| Label and value ("Username", the name) | Two separate texts | One pair in most rows |
| Reveal | "Reveal", without saying of what | The same |
| Copy | "Copy username"; "Copied" is announced | "Copy ..." |
| Ring | "17 seconds left", then "17" again | "17 seconds left" |
| Numbers, Special character | A button with value 1, not a checkbox | A switch |
| Sort menu | Buttons in a "popover" group; the tick is part of the name | A menu |
| Generator sheet | The page behind is hidden from the reader. Not marked as a dialog | A sheet |
| Shown password | Its text is in the tree while shown | The same |

Order is as drawn otherwise. Every drawn button has a name and can be
pressed. Arrow keys move our own selection, marked "selected"; keyboard focus
does not move with it, so VoiceOver may not follow. Each row is also a Tab
stop.

## `ui`: what was awkward

Bugs worth sending upstream, most useful first:

1. **A row's `on_input` that answers `Pass` keeps the wheel from the list
   around it.** Two tests in `wheel_tests.blood` show it. Workaround: the row
   sends the wheel message itself.
2. **The Mac host never delivers right-clicks**, though `ui` has the event.
   The shim catches them and posts the event.
3. **No hook after drawing**, needed to place a native view. We copied
   `Runner.next` (`turn.blood`, 88 lines), which must follow every update.
4. **Memory stays high while anything redraws** (above). `./run.sh drive
   memory` shows it.
5. **A wrong message**: a closure that itself holds closures, given to a
   helper that is not `@inline`, is refused as "second-class". `@inline`
   fixes it; the message does not say so.
6. **A borrow refused without a clear reason**: `field_of(row, key)` as an
   argument beside `mut v` is refused, the same text by place is accepted.

Missing: an ellipsis for long text; the system's light or dark; menu bar and
status item; heading, checkbox, menu and dialog roles; vertical centring of a
button's label; a palette for `ui.kit` menus (the sort menu is grey among our
browns); secure field; concealed clipboard.

Traps: state changed outside a message is not redrawn; a key bound on the
window comes before a focused button's own Return.

**Secrets.** The passphrase crosses in a linear type and is wiped. The vault
is wiped on lock (tested). Two limits: `Runner.send` needs a state that can
be dropped, so the compiler cannot prove the vault is wiped; and a password
on screen is copied into `ui`'s text and accessibility buffers, which we
cannot wipe.

Pleasant: whole screens passed the checker nearly at first try; errors point
at the exact place; screens test without a window; redrawing only what
changed is one number per panel; the program can photograph itself.

## All 45 desktop screens

From this evidence and the scout's table (`scout.md`, section 4):

| | Screens | Now |
|---|--:|---|
| Drawable | 26 | One of them, Health, was drawn here |
| Needed a secure field | 10 | Unblocked: the shim's field works here |
| Take dropped files | 6 | Drawable; the drop needs a native shim, not tried. A file dialog can stand in |
| Camera: Scan, TakePhoto | 2 | Blocked in `ui`. A native camera view over Blood's window is possible, not tried |
| PDF: Preview | 1 | Pictures and text yes. PDF pages need PDFKit in a shim, not tried |

**Size.** The desktop app's screens are 8,413 lines of Compose, blanks and
comments included. Expect about as much Blood, plus a Mac shim several times
today's 253 lines (camera, drop, PDF, Touch ID, session lock, links), and
another shim for each of Windows and Linux. There is no basis here for a time.

**Risk.** Low for drawing and speed. Medium for upkeep: Blood is at 0.0.22,
the toolkit runs on macOS 15 and arm64 only, and we would carry a copy of its
loop. High for accessibility until a person has tried it, and for text entry
in Japanese and Chinese, which was not tried at all.

## Safety

- The package declares random bytes, the clock and standard output only: no
  files, no network. The shim is native code, which that does not bind; read,
  it opens no file, network connection or keychain. `ui` itself writes a PNG
  when the test asks for a frame.
- Every entry is made in memory from a fixed seed. Sites end in `.example` or
  `.test`. Codes use the RFC 6238 test keys.
- Copies went to a private pasteboard, `vulti-proto`, and it was empty after
  5 seconds. The general clipboard is used only with `UP_GENERAL=1`, which
  the driver removes and which was never set.
- Input was made inside the program. The window does come to the front at
  start; the driver asks to give the front back, which macOS does not always
  grant. It took the front during these runs.

## Run it

    cd /Users/dev/Dev/Vulti/vulti-blood/blood/ui_proto
    ./run.sh build            # modules from git HEAD, check, 6 tests, build
    ./run.sh look             # a window for a person, ten minutes at most
    ./run.sh drive list       # or unlock keys entry kinds copy menus more
                              #    look time memory idle

Output goes to `/private/tmp/vulti_proto`. `look` ends with "Alarm clock"
when its time is up. `drive` stops its own process by pid, within 28 seconds.

The package reuses the probe's lock file unchanged; its packages were copied
from `ui_scout/ui_probe/.blood`, nothing was fetched. That copy is 375 MB,
ignored by git. The last build took its modules from commit `ba7ea70`.

## For a person to try

With `./run.sh look`, any passphrase:

1. **VoiceOver** (Cmd+F5): walk Unlock, the list, a login with a code, the
   generator. Is the passphrase field found? Do rows read well? Can a row be
   opened? Does it follow the arrow keys?
2. **Typing**: fast typing in search; then Japanese or Chinese input there.
   Does the candidate window sit at the caret?
3. **Trackpad**: scroll the list slowly and with a flick. Does it glide and
   stop as other Mac lists do?
4. **Right-click** a row; try each item. Also with Control-click.
5. **Resize** from every edge; hide the sidebar; go full screen.
6. **Dark mode**: switch it in System Settings while the window is open.
7. **A non-Retina screen**: is small text sharp? Drag between two screens.
8. **Status item**: is it in the menu bar, and does Lock work?
9. **Second window**: open an entry in one, lock, and see both go.
