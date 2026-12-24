# Phase 5 scout: can Blood draw the desktop app?

Date: 2026-12-24. Blood 0.0.22 (`#609f4152`), macOS 26.6, Apple M5 Max.
The machine was busy (load 11 to 20), so timings are rough.

Revised the same day: `ui` has now been fetched (v0.0.22, as locked in
`ui_probe/package.lock`). All six probes compile. Five ran in real windows
and were observed; the clipboard one was left out on purpose.

## Recommendation

**Unchanged: on the Mac, native widgets over Blood logic. Not yet a full
Blood UI on any desktop.** The reasons have changed. `ui` is better than
its signatures could show, and what is missing is now certain.

For Blood's `ui`:

- It works. Windows open about as fast as AppKit's, use similar memory,
  sit idle at almost no CPU, and show up in the accessibility tree.
- A real `NSSecureTextField` could probably sit inside a Blood window: the
  Mac host has code for native views beside its own. Not tried.

Against it, on the Mac:

1. No secure field. Ten of the 45 screens need one. A field that paints
   dots was built; it lacks what matters (section 2).
2. **A right-click never reaches the app.** Blood's README says so.
3. The menu bar is fixed. An app cannot add an item to it.
4. macOS 15 and arm64 only. Vulti's Mac app targets macOS 14, and its core
   is also built for Intel. This one applies to the hybrid too.

And on the desktops phase 5 would really replace: Linux has no screen
reader support, and no input method under Wayland, and Blood calls Windows
"Experimental". Vulti already has a native Mac app (`apple/`, SwiftUI) with
secure fields, a menu bar item, AutoFill and ten translations; the Compose
app runs on macOS "for development only". So "the Mac first" would replace
the app with the least to gain. That is for the owner to decide.

What would change this: an `NSSecureTextField` shown working inside a Blood
window, then right-clicks and menu items from Blood itself.

## Where the facts come from

| Source | What it gave |
|---|---|
| `ui` and `ui.app` source at v0.0.22, from Blood's package cache | what the toolkit really contains |
| the probes, run | what it does on this Mac |
| `blood guide`, `share/skill/pkg.sig` | how it is said to be used; signatures of the packages not fetched, such as `ui.desktop` |

Rows below about `ui.desktop` are still from signatures only. Linux and
Windows are read, not run.

Blood's own words on maturity:

- README: "Blood is early pre-alpha and will change a lot, with no
  backward compatibility before 1.0." and "**Do not use them in
  production**" of its cryptography and TLS.
- README, platforms: Windows x86-64 is "Experimental". macOS is "macOS 15+
  on Apple Silicon".
- `blood guide packages` marks some packages "*early*". `ui`, `ui.app` and
  `ui.desktop` are not marked. `ui.desktop` is described as "file dialogs,
  links, dock badges and notifications on macOS; dialogs and links on
  Windows".
- `ui` marks three host abilities **Reserved**, not Active:
  `ExternalPump`, `ReduceMotion`, `FileDrop`
  (`CAP_RESERVED_MASK = 0x38000`). This is its only per-feature marking.

## 1. Inventory

"Present" means it is in the source or signatures; **ran** means a probe
used it here.

| Area | State | Evidence, and what is missing |
|---|---|---|
| Windows | **ran** | `ui.app.run`, `ui.Window.open`; standard, floating panel, overlay; full screen, minimum size, tabs. Content starts under the close and zoom buttons, so the app must leave room |
| Several windows | **ran** | `ui.app.Runner`, `Shell.window` |
| Widgets | **ran** (button, field, menu) | `ui.kit`: button, checkbox, radio, switch, select, slider, tabs, segments, field, menu, popover, dialog, drawer, toast, tooltip, card, accordion, progress, badge, avatar. Drawn by Blood, not native controls |
| Layout | present | rows, columns, stacks, grid, `Fill`/`Hug`/`Fixed`, min and max |
| Text shaping, fallback fonts | present, quality unknown | CoreText on the Mac, HarfBuzz on Linux, DirectWrite on Windows (manifest) |
| Right-to-left | partly | `bidi_class`, `bidi_offsets` place the caret. Nothing mirrors a layout |
| Emoji | present | an emoji icon kind; emoji inside text unknown |
| Text input | **ran** | `ui.TextField`: selection, undo, redo, cut, copy, paste; multi-line `v.editor` |
| Input methods | Mac: implemented, not tried | the Mac view is an `NSTextInputClient` with marked text. Windows uses IMM32. Linux: none on Wayland (README; the protocol files are not shipped); on X11 only dead keys and Compose were found |
| **Secure text field** | **absent** | confirmed: no such field in the source, and nothing turns on secure input |
| Focus, keyboard | present | Tab order, focus traps, key bindings, focus-visible |
| **Mac menu bar** | **fixed** | the host builds App, Edit, View and Window menus. No call adds an item |
| **Context menu** | **not on a right-click** | the desktop hosts report only the left button. `ui.kit.menu_with` draws a menu in the window, from a button: **ran** |
| **Tray, status item** | **absent** | |
| File dialogs | present | `ui.desktop.open_files`, `save_file` (Mac, Windows) |
| Files dropped in | reserved | `CAP_FILE_DROP` |
| Drag inside the window | present | `v.on_drag`, `DragController` |
| Long lists | **ran** | `v.scroll`, `v.list` with `ui.VList` for only the visible rows |
| Images | present | raw RGBA upload; `image` decodes files |
| Animation | present | springs, transitions |
| Dark mode | by hand | `Theme.Dark` or `.Light` set by the app; `ui.app.run` is dark. Nothing reads the system's setting |
| Accent colour | by hand | `ThemeSpec.with_accent`; the system's is not read |
| High-DPI | present | backing scale, UI scale |
| Accessibility | Mac: **ran**. Linux: none | Windows has a UI Automation provider with invoke, value and toggle. Linux has a D-Bus file, switched off. Twelve roles: group, grid, scroll view, list, list item, heading, label, button, text field, switch, dialog, embed. No checkbox, radio, tab, menu, slider, image, link or secure field |
| Clipboard | text, files, PNG | on the Mac only the general clipboard; no "concealed" type and no expiry, which a password manager needs |
| Notifications, dock badge | present on the Mac | "bundle-guarded": need a real app bundle |
| Global shortcuts | present | `register_hotkey` |
| Hidden from screen sharing | present | `set_screen_share_private` |
| Keychain | present | `ui.desktop.CredentialHost`. No Touch ID, no Secure Enclave |
| **Localisation, plurals** | **absent** | no locale, catalogue or plural rule in `std` or `ui` |
| **App bundle, Info.plist, signing, sandbox** | **absent** | `blood build` writes a program or library. Xcode's tools would have to do the rest |
| **URL scheme, launch at login, auto-update** | **absent** | |
| **Printing** | **absent** | the desktop app does not print either |
| **Camera, PDF pages** | **absent** | `pdf` reads structure and raw text, it does not draw pages |

## 2. The six probes

### Side by side

`blood/ui_scout/ui_probe` uses Blood's `ui`. `blood/ui_scout/native_shell`
is AppKit calling the ported modules through C.

| Probe | Blood `ui` | Native shell |
|---|---|---|
| (a) counting button | ran: "Pressed 2 times" after two accessibility presses | ran: the same |
| (b) text and password | ran: typed text arrived; the password shows as dots, but as a plain `AXTextField` | ran: `NSSecureTextField`, subrole `AXSecureTextField` |
| (c) 5,000 rows, search | ran: typing "499" left 15 rows. The wheel was tested only without a window | ran: 5,000 to 22 rows |
| (d) shortcut, menus | ran: Cmd+N counted twice; a drawn menu opened from a button and picked. **No menu bar item, no right-click** | ran: a real menu item; a context menu (not opened) |
| (e) second window | ran: two windows, a press in one updated both | ran: two windows |
| (f) copy | **compiled, no copy made**: `ui` can only write the general clipboard | ran, on a private pasteboard |

| Measure | Blood `ui` | Native shell |
|---|---|---|
| Start to window on screen, new build | 545 to 748 ms, 8 starts | not measured |
| The same, later starts | 133, 143, 211 ms (probe a) | 167, 172, 186 ms |
| Footprint | 30 to 32 MB; 42 MB with the list; 45 MB with two windows | 28 to 34 MB with the list |
| Resident | 83 to 99 MB | 93 to 106 MB |
| CPU over 10 s idle | 0 to 0.02 s; 0.06 to 0.08 s with two windows | 0 to 0.01 s |
| Program size | 1.59 to 1.64 MB, nothing else to ship | 112 KB, plus 367 KB and 202 KB of Blood libraries |
| Filter 5,000 rows | 0.07 to 0.10 ms, without drawing | 2.8 to 4.5 ms, with the table reload |
| Rows in the accessibility tree | the 26 in view; the source gives the true count | all 5,000 |

The start times come from one outside timer for both. It sees the window
appear, not its first pixels. A first batch of starts was thrown away:
earlier probe windows had been left open by mistake. **The two filter times are not comparable**:
Blood's leaves out Metal and real text shaping, and matches with a plain
`contains`, not `list_model`.

How it was worked: four tests drive (a) to (d) with no window
(`ui.Scene`, `ui.FakeShell`) and pass. Then `drive.swift` started each
program, pressed buttons through accessibility, and sent keys to that
program only. Mouse events sent that way did not arrive, **not even left
clicks**, so the right-click finding rests on Blood's README and source,
not on that test.

### The dots field

There is no secure field in `ui`, so (b) keeps the text apart and shows a
second field holding one dot for each character. Editing in the middle
works. It lacks:

- **Secure input.** macOS does not hide the keys from other programs.
- **The role.** VoiceOver is told it is an ordinary text field, though its
  value is only dots.
- **No-copy and no-dictation.** Copying should give dots, since only dots
  are in the field (read, not tried). Nothing refuses dictation.
- **Hidden composition.** An input method would show what is being composed.
- **Wiping.** The text stays in ordinary memory, and in the undo history.

### How accurate the docs and signatures were

The first draft was written from signatures alone. On the first real check
two kinds of error came back, in seven definitions. Nearly every call was
right as written.

| Correction | Was it documented? |
|---|---|
| Only a function called `main`, or a test, may provide `ui.WindowHost`; each probe needed its own namespace | the guide's example uses `main`; the signatures cannot show the rule |
| `TextField.apply_change` returns a value that must be thrown away | yes, in the signature. My error |
| `ui.Button.Right` exists, but is never sent on the desktop | the signature misleads; the README is plain |
| Of several top-level nodes only the first was drawn, with no error | not found in the README or guide |
| Content is drawn under the window's close and zoom buttons | not found in the README or guide |
| `VList` trusts the heights it is given; rows laid out shorter left a third of the list empty | not found in the README |
| The menu bar, and native views beside Blood's, are in the Mac host | not in the signatures |

### More on the native shell

`blood/ui_scout/native_shell/main.swift` (AppKit) calls the ported modules
through their C seams. This is the hybrid.

    blood/ui_scout/run.sh probe

| Probe | Compiled | Ran | Observed |
|---|---|---|---|
| (a) | yes | yes | "Pressed 2 times" after two calls to the button's action |
| (b) | yes | yes | `NSSecureTextField` filled by Blood's `genpass`, shown as dots, subrole `AXSecureTextField` |
| (c) | yes | yes | Blood's `list_model` filters 5,000 rows: 1,000, 1,000, 22 and 5,000 rows, 2.8 to 4.5 ms including the reload |
| (d) | yes | yes | Cmd+N reached the menu item; the table has a Copy context menu (not opened) |
| (e) | yes | yes | two windows, seen from another process |
| (f) | yes | yes | a private pasteboard held the chosen row's name |

The program drove itself by calling its own handlers; nobody clicked or
typed. A second program (`observe.swift`) read its windows and
accessibility tree: all controls present, 5,000 rows. This shell already
had Accessibility and Screen Recording permission, so nothing prompted.

| Measure | Value |
|---|---|
| Start to first window drawn | 154.5 ms (one run) |
| Memory with 5,000 rows | 34 MB footprint, 106 MB resident |
| Idle CPU | 0.01 s over 10 s |
| Size | 112 KB program, 367 KB `list_model`, 202 KB `genpass` |

## 3. Calling the existing logic

**Blood modules as packages: works, with a constraint.** A test program
called `genpass.strength_line` and `list_model.file_size` directly, no C.
The workspace file must sit above every member. From inside
`blood/ui_scout` Blood refuses both ways round it:

    member `../genpass` is not inside the checkout
    links/genpass: is a symbolic link, and a package path is a real directory inside the checkout

So a real UI program needs a `workspace.blood` in `blood/` or the
repository root. `run.sh imports` shows it working on copies.

**The Rust core through C: works.** A Blood program declared
`extern service RustGenpass`, linked the existing Rust
`libvb_genpass.dylib` and called `vb_genpass_strength_line`: "Takes about
22,000 years to guess." The library must be copied inside the package;
Blood refuses a `lib_dirs` path outside it. `run.sh rust` repeats this.
Vulti's own `vulti-ffi` was not tried.

**Blood logic from Swift: works.** That is the native shell above, with two
Blood libraries loaded in one process.

## 4. The desktop app's screens

`UiState.kt` has 45 screens. `App.kt` adds nine overlays. "Drawable" is a
prediction from section 1. Any screen with a context menu needs another way
to open it.

| Mark | Count | Screens |
|---|--:|---|
| Drawable | 26 | Loading, Inbox, ShowCode, ShareAsk, Busy, Result, Sharing, EditSharedNote, Site, AddFile, Pending, Settings, SharingPane, SharingKind, SharingMember, BotAlways, GrantLogins, AddCode, KeyShown, PictureMade, Health, Activity, Backup, Docs, KeepBackup, SecondDevice |
| Needs something reserved | 6 | Home, VaultList, Detail, ChoosePicture, KeyOpen, RestoreOffer: they take dropped files. A file dialog can stand in |
| Blocked: no secure field | 10 | VaultName, NoVault (setup and join), Edit, AddLocked, AddItemLocked, Rename, KeyForm, ExportKey, OpenKey, CheckKey |
| Blocked: no camera | 2 | Scan, TakePhoto |
| Blocked in part: no PDF pages | 1 | Preview (pictures and text are drawable) |

The password generator is part of Edit. Unlocking runs through Home, Busy
and ShowCode. Importing is an overlay.

Overlays: help, password import, code import, code ask, agent access,
member ask, login ask, error, asking. All nine look drawable, except any
hidden field inside them, which was not checked one by one.

Platform integrations the app has:

| # | Integration | With Blood |
|--:|---|---|
| 1 | Menu bar (File, Vault, Help) | absent: the bar is fixed |
| 2 | In-window shortcuts | drawable |
| 3 | Daily reminder: tray icon, notification | tray absent, notification present on the Mac |
| 4 | Lock when the session locks | absent |
| 5 | Lock when idle | present (timers) |
| 6 | User check (Hello, polkit) | absent |
| 7 | Device keys (TPM) | absent |
| 8 | Secret store | present on the Mac |
| 9 | Copy a secret, clear it later | copying plain text only |
| 10 | File dialogs | present on the Mac and Windows |
| 11 | Files dropped in | reserved |
| 12 | Camera, QR reading | absent |
| 13 | PDF pages | absent |
| 14 | Hidden from screen capture | present |
| 15 | Following light and dark | absent |
| 16 | One running copy per account | write it |
| 17 | `otpauth://` links | absent |
| 18 | Browser bridge: local socket, caller check, host registration | not `ui`'s job; stays behind the seam |
| 19 | Local agent (MCP) | same |
| 20 | Finding devices (mDNS), relay | same |
| 21 | Folder shared between accounts | same |
| 22 | Joining Wi-Fi | absent |

A search of the desktop source found no global shortcut, no autotype and
no updater. AutoFill exists only in the native Mac app and on phones.

## 5. The first slice

**VaultList, Detail, Health**: the most used screens, over modules already
ported, with no secure field in the way.

| Screen | Logic | Needs from the shell or `ui` |
|---|---|---|
| VaultList | `list_model`, `item` | search field, 5,000-row list with letter sections, sort and kind menus, context menu. Dropped files wait (reserved) |
| Detail | `item`, `totp`, `login_page` | reveal button, countdown ring, **a concealed clipboard that clears** (absent in Blood: a small native call), opening a link |
| Health | `health`, `list_model` | grouped list and links. The breach check needs the network, behind the seam |

Edit, with the generator, should be fourth. It is easy in the hybrid and
blocked in a pure Blood UI.

In the hybrid this slice belongs in the existing SwiftUI app, behind a
build switch, replacing its list and health logic. That also tests phase 4.

## 6. What blocks shipping on the Mac, in order

| # | Absence | Would a native shim fix it? |
|--:|---|---|
| 1 | Secure fields | Probably, by placing a real `NSSecureTextField` in Blood's window (below). Not tried |
| 2 | Right-click | In part: a native view on top would get it. Better fixed in Blood |
| 3 | Accessibility works, but is short of roles (menu, checkbox, link, secure field). Input methods are written but not tried | No. Test both first |
| 4 | macOS 15 and arm64 only | No. It needs a Blood target |
| 5 | Menu bar, tray, session lock, Touch ID, concealed clipboard, URL links | Yes: ordinary AppKit calls beside Blood, through C or `objc` |
| 6 | Signing, sandbox, bundle | Yes, by Xcode's tools. Whether a `ui` program runs in the sandbox is unknown |
| 7 | Localisation | Yes: pass translated text in, as the seams do now |
| 8 | Auto-update | Yes, outside Blood. No updater was found in the Mac app either |

**Can Blood draw into a view we supply?** No, on the Mac. The other way
round looks possible.

- `blood_ui_open` always makes its own `NSWindow`, content view and Metal
  view. `ui.Window.adopt` takes back a Blood window handle, not an
  `NSView`. Blood's loop runs the app; letting a host run it is reserved.
- **A native view inside Blood's window** is planned for: the host finds
  views placed above its Metal view and passes them the mouse, keys and
  drags. Its `blood_mac_nswindow` returns the window, but it is only in the
  C source, not the signatures, and was not in the built probe. A small
  Objective-C shim would be needed.
- iOS has `ui.ios.Surface`, which draws frames for a host's view
  controller. A Mac equivalent is what to ask Blood for.

So "Swift hosting a Blood view" is not available today. "Swift widgets
calling Blood logic" is, and it ran.

## 7. For a person to do

1. Look at each `ui` window. Close it to stop:

       cd /Users/dev/Dev/Vulti/vulti-blood/blood/ui_scout/ui_probe
       blood run ui_probe.counter.main
       blood run ui_probe.fields.main
       blood run ui_probe.rows.main
       blood run ui_probe.menus.main
       blood run ui_probe.windows.main

   This one replaces your clipboard when you press Copy:

       blood run ui_probe.clipboard.main

2. In them, judge what a program cannot: turn VoiceOver on (Cmd+F5) and
   walk the controls; type Japanese in `fields`; scroll `rows`, and see
   whether VoiceOver gets past the rows in view; click and right-click in
   `menus`, where the left count should rise and the right one should not.
3. Click through the native shell, and right-click a row. Copy here
   replaces the clipboard:

       blood/ui_scout/run.sh shell

## Files

`blood/ui_scout/`: `run.sh` (repeats everything; `run.sh ui` for the
probes), `ui_probe/`, `native_shell/`, `rust_core/`, `imports/`. `package.lock` is
the locked fetch, unchanged. Nothing outside this folder and this report
was changed.
