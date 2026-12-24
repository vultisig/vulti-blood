# Native controls inside a Blood window

Date: 2026-12-24. Blood 0.0.22, `ui` as locked by the scout, macOS 26.6,
Apple M5 Max, one Retina display. Follows `scout.md`, and corrects it in
three places (end of section 2).

## Answer

**Yes on the Mac: "Blood draws the window, native shims fill the gaps"
works.** All five gaps were filled in one running program, by 275 lines of
Objective-C. The secure field is a real `NSSecureTextField` in Blood's own
window, with secure input on, Tab order intact, and its text wiped on both
sides.

**It is workable, not yet better than the hybrid already chosen** (SwiftUI
widgets over Blood logic). For the Mac app I would keep the hybrid:

- It rests on parts of `ui` that are not promised: one C function missing
  from its signatures, one view found by class name, and a copied 80-line
  loop. Blood says it will change "with no backward compatibility before 1.0".
- VoiceOver meets the native fields after everything Blood draws, not in
  their place on the page. The shim cannot mend that.
- It still needs macOS 15. (So do the Blood libraries in the hybrid.)
- What it would buy, one UI for every desktop, it does not buy yet: the
  same trick fails on Windows and on Wayland as `ui` stands (section 5).

What this changes: the scout's first blocker, the secure field, is gone as a
reason against a Blood UI on the Mac. What is left is stability, screen
readers and the other two desktops. Four requests to Blood (section 4)
would remove most of the fragility.

## 1. The gaps

| Gap | Result | Caveats |
|---|---|---|
| Secure field | **works with caveats** | VoiceOver order; a drawn menu must take the keyboard from it by hand; layout probably stands still while a window edge is dragged |
| Menu bar item with a shortcut | **works** | add it after the first window opens. The app menu takes the first window's title as the app's name |
| Context menu on a drawn row | **works with caveats** | tried with events made inside the program, not a real mouse. Drawing stops while the menu is open. No "show menu" action for VoiceOver. Nothing arrives from a right-click on a menu Blood draws (read, not tried) |
| Status item (tray) | **works** | none found |
| Concealed clipboard, expiring | **works**, on a private pasteboard | the general one is built and was never run |

## 2. What was built and seen

`blood/ui_scout/native_in_blood/`: a `ui` program with two windows. The shim
is in the same program, listed as `c_sources` in `package.blood`. The
packages are the scout's, copied from its folder; the lock file is the same
byte for byte and nothing was fetched.

    cd /Users/dev/Dev/Vulti/vulti-blood/blood/ui_scout/native_in_blood
    ./run.sh build
    ./run.sh drive field      # or: tab click menus right scroll popup clip wipe
    NIB_LATE=1 ./run.sh drive scroll
    ./run.sh time
    blood test nib            # two tests with no window

`drive` starts the program, works it, prints what it saw and stops that one
process. The program also ends itself after 28 seconds. Values were set
through accessibility; keys, clicks and right-clicks were made inside the
program and put in its own event queue, so they took the path real ones take
through Blood's loop. Wheel steps were put in Blood's queue directly.

### The secure field

| Question | Seen | Run |
|---|---|---|
| In the accessibility tree | role `AXTextField`, subrole `AXSecureTextField`, under Blood's window | `field` |
| Takes focus and text | yes, by accessibility, by click and by typed keys | `field`, `click` |
| Secure input | `IsSecureEventInputEnabled()` is on while it has focus and off after, both ways | `field`, `tab` |
| Tab | Name (drawn), Password (native), Website (drawn), and back with Shift+Tab; typing went to the right field each time | `tab` |
| Clicking between them | focus moves both ways | `click` |
| The value reaches Blood | 15 bytes for `correct-horse-9`, and its checksum matches one worked out separately | `field` |
| Held in a linear type | `Secret` in `shim.blood`; a caller that forgets to wipe it does not compile | |
| Wiped | 24 random letters: one copy in the program's memory while typed, none after submit, as UTF-8 or UTF-16 | `wipe` |

The memory check reads all the program's writable memory. It does not see
the window server, the keyboard driver, or single letters in old key events.

How Tab works: under each native field Blood lays out an invisible button.
Blood's focus stops there and the shim gives the field the keyboard. When
Tab is pressed in the field, the shim hands the key back to Blood, which
knows what comes next.

### Moving with the page

| Case | Seen |
|---|---|
| Scrolling | the field follows; half out of the list it is cut at the edge (picture checked) |
| Scrolled fully out | hidden; it loses the keyboard, which does not come back by itself |
| Window resized by the program | follows, at the new width |
| Drawn menu over it | the menu is drawn above the field, shadow included (picture checked) |
| Blood's redraws | the field and its text survive |
| Second window | has its own field in the right place; it was not typed in |
| Retina (2x) | sharp and aligned. A 1x screen was not available |

**Timing needed a fix.** With `ui.app`'s own loop the field came late when
scrolling: out of place by up to 30 points, for up to 18 ms, about one
frame. There is no moment in that loop between drawing and waiting. With
the loop copied and one call added there (`turn.blood`), the field was never
more than 0.1 point out of place.

### The other four

- **Menu bar** (`menus`): a "Vault" menu. Cmd+L reached Blood whether a drawn
  or a native field had the keyboard. A shortcut declared in Blood (Cmd+N)
  worked only when no native field had it. So shortcuts belong in the real
  menu.
- **Context menu** (`right`): the shim catches the right-click or
  Control-click and posts it to Blood as a right button press. `ui` then
  finds the row by itself, and the menu named the right one three times out
  of three.
- **Status item** (`menus`): seen in the accessibility tree; choosing an item
  reached Blood.
- **Clipboard** (`clip`): `ConcealedType` and `TransientType` set, kept off
  other devices, and empty after 3 seconds.

### Corrections to `scout.md`

- `ui` does have a layout node for native views: `View.surface`, "a native
  subview placeholder slot (`WKWebView`, `NSView`, etc.)". It gives the
  rectangle, the clip, and whether it is visible.
- "A right-click never reaches the app" is true of the Mac host, but the
  rest of `ui` handles one if it is posted with `Window.post_event`.
- `blood_mac_nswindow` can be linked and works.

## 3. How fragile it is

| The shim relies on | Kind | If Blood changes it |
|---|---|---|
| `View.surface`, `Scene.surfaces`, `Window.post_event`, `Shell.fd`, `Runner.window_handle` | public | the compiler says so |
| `blood_mac_nswindow` | in the C source only | the link fails |
| `Runner.take_slot`, `restore_slot`, to read the layout | public, marked "Internal" | the compiler says so |
| `Runner.next`, copied | copied code | **silent**: it must be compared at each update |
| the drawing view found by its class name, `UiMetalView` | private | **silent**: no fields appear |
| views above the drawing view get mouse and keys | behaviour of the host, written for this | **silent**; `drive` would show it |
| the menu bar is built once, with the first window | behaviour | **silent**: the menu goes missing |
| Blood points equal AppKit points | true until the app sets a UI scale | fields misplaced |

Problems found on the way:

1. A drawn menu does not take the keyboard from a native field: letters
   went into the password, and Escape did not close the menu. The app must
   call `nib_secure_leave` when it opens one.
2. Blood reports focus arriving on a node one event late. Used at first, it
   pulled the keyboard back after a click elsewhere. Comparing the focus on
   each turn fixed it.
3. **Dragging a window edge** (read, not tried): `ui` redraws its layout
   during a drag only if there are no `View.surface` nodes. With one, the
   page probably stays as it was until the mouse is let go.
4. Accessibility lists the native fields after Blood's whole tree, and
   Blood leaves an unnamed group where each belongs.

## 4. What to ask of Blood

1. **A call after drawing and before waiting** in `ui.app`, with the
   surfaces. It removes the copied loop and the internal calls.
2. **`Window.native_handle()`** in the signatures, giving the window and
   the drawing view.
3. **Right-clicks sent by the desktop hosts.** The rest of `ui` is ready.
4. **A focusable `View.surface`**: a Tab stop, and a place in the
   accessibility tree that the app's own view can fill.
5. Layout during a window drag when surfaces exist.
6. Drawn menus taking the keyboard from native views.
7. Menu bar items, and the app's name. The shim does this well enough.

## 5. Cost

| Part | Lines |
|---|--:|
| Shared: window lookup, event queue (`core.m`, `nib.h`) | 62 |
| Secure field (`secure.m`) | 122 |
| Menu bar, status item, right-click and context menu (`menus.m`) | 72 |
| Clipboard (`clip.m`) | 19 |
| Blood's side of the shim and the demo's main loop (`shim.blood`) | 153 |
| The copied loop (`turn.blood`) | 94 |

More secure fields cost nothing. Another kind of text control would need
most of `secure.m` again.

| Measure | This program | Pure Blood (`counter`) | Native shell |
|---|---|---|---|
| Start to window, 5 starts | 111 to 133 ms | 131 to 142 ms, first 574 | 154 to 169 ms, first 581 |
| Program size | 1.76 MB | 1.59 MB | 112 KB, plus 585 KB of Blood libraries |
| Footprint | 47 MB, two windows | 29 MB, one window | 28 MB |
| Resident | 98 MB | 89 MB | 99 MB |
| CPU over 10 s idle | 0.10 s | 0.00 s | 0.00 s |

Same method as the scout, on a busy machine (load about 9). The first start
of a new build is slow; this program had been started before, so its first
is not comparable. The sizes include its test code. Two windows explain most
of the footprint and idle CPU: the scout's own two-window probe, with no
native views, took 45 MB and 0.06 to 0.08 s. The rest was not looked into.

## 6. Windows and Linux, from the source only

| | Would the trick work? | Missing for a password field |
|---|---|---|
| **Windows** | **Not as it is.** Blood's picture is a DirectComposition layer placed *above* the window's children (`CreateTargetForHwnd(..., TRUE)`), so an `EDIT` control would be hidden. There is a fallback without that layer, but no way to ask for it. The window also lacks `WS_CLIPCHILDREN` | the layer below the children, with a hole or a second layer for menus; a public window handle (`ui_win_hwnd_for_host` exists "for internal shell tests"); Tab between the two |
| **Linux, X11** | **Perhaps.** A child X window over the Vulkan one is possible. But `ui` uses XCB and its own loop, so a GTK entry means running GTK's loop too | a handle (none found); focus and Tab; drawn menus would appear under the child |
| **Linux, Wayland** | **No.** Nothing in `ui` makes a subsurface, and GTK cannot put a widget in another toolkit's surface | everything above |

All three hosts report only the left mouse button. None has the Mac host's
code that shares input with native views.

On Linux a native field gains less. No match for Mac secure input was found
in `ui`, and Wayland does not let one program read another's keys. A field
**drawn by Blood** with a password role, no copying, no input method and a
wiped buffer may be the better request there. Screen readers are switched
off in `ui` on Linux in any case.

## 7. For a person to do

    cd /Users/dev/Dev/Vulti/vulti-blood/blood/ui_scout/native_in_blood
    ./run.sh build && ./run.sh look

It closes itself after ten minutes. In it:

1. Turn on VoiceOver (Cmd+F5) and walk the page. Is it usable that the
   password fields come last?
2. Drag a window edge slowly. Does the page freeze until you let go?
3. Right-click and Control-click a row with a real mouse. Choose an item.
4. Scroll the list fast on a trackpad. Does its password field stay glued?
5. Type in a password field with a real keyboard and press Return; try
   Japanese input, where it should be refused.
6. Move the window to a non-Retina screen, if there is one.
7. The real clipboard. **This replaces what you have copied.** Press Copy,
   see whether your clipboard manager ignores it, and that it is empty after
   20 seconds:

       NIB_GENERAL=1 ./run.sh look

Not tried by anyone: the macOS sandbox, a signed app, light mode, AutoFill.

Nothing outside `blood/ui_scout/native_in_blood/` and this report was
changed. Nothing was committed.
