# Phase 5 scout: can Blood draw the desktop app?

Date: 2026-12-24. Blood 0.0.22 (`#609f4152`), macOS 26.6, Apple M5 Max.
The machine was busy (load 11 to 17), so timings are rough.

**No Blood-drawn window was built, run or seen.** The toolkit, `ui`, is not
in the standard library or the installed toolchain. It is a separate
package that `blood pkg` fetches from GitHub, and this scout was not
allowed to download. So what follows about `ui` is **read** from its
signatures and manifests. What was **run** is marked so: a native window
over Blood logic, and the two ways of calling existing logic.

## Recommendation

**Not yet for a full Blood UI, on any desktop. On the Mac, hybrid: native
widgets over Blood logic.**

1. The signatures of `ui` 0.0.22 have no secure text field, no call that
   installs a Mac menu bar, no tray item, and no way to put a Blood view
   inside a native window on the Mac. Ten of the desktop app's 45 screens
   need a secure field, among them setup, rename and the login form.
2. The hybrid ran: AppKit controls over the ported `list_model` and
   `genpass`, all six behaviours, 5,000 rows filtered in 3 to 5 ms, every
   control visible in the accessibility tree.
3. Vulti already has a native Mac app (`apple/`, SwiftUI, macOS 14 and
   later) with secure fields, a menu bar item, AutoFill and ten
   translations. A Blood-drawn Mac app would replace that, not Compose:
   the Compose app runs on macOS "for development only".

The third point questions phase 5's order, "the Mac first". The app that
phase 5 would replace is on Windows, which Blood calls "Experimental", and
Linux, where `ui.desktop` compiles only a file named `desktop_stub.c`.
That is for the owner to decide.

What would change the "not yet": fetching `ui` and running the six probes
(below), then a secure field and a menu bar call in Blood itself.

One blocker applies to the hybrid too. Every Blood library here is built
for **macOS 15 and arm64 only** (`minos 15.0`, one architecture). Vulti's
Mac app targets macOS 14, and its core is also built for Intel.

## Where the facts come from

| Source | What it gave |
|---|---|
| `blood guide ui`, `packages`, `ffi`, `traps`, `std` | how `ui` is used, what it is said to do |
| `share/skill/pkg.sig` in the toolchain | every public signature in `ui` and its siblings (3,971 lines) |
| `package.blood` of `ui`, `ui.app`, `ui.desktop`, `objc`, from Blood's local Git cache | which native files and frameworks are used |

Not readable: `ui`'s source, READMEs and tests. Of 407 files under
`pkg/ui` at v0.0.22, 393 have no contents in the local cache; the 14
present are manifests. "Absent" below means **no such name in the
signatures**; something undocumented inside the native host would be missed.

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

All read, none run. "Present" means a public signature exists.

| Area | State | Evidence, and what is missing |
|---|---|---|
| Windows | present | `ui.app.run`, `ui.Window.open`; standard, floating panel, overlay; full screen, minimum size, tabs |
| Several windows | present | `ui.app.Runner`, `Shell.window` |
| Widgets | present | `ui.kit`: button, checkbox, radio, switch, select, slider, tabs, segments, field, menu, popover, dialog, drawer, toast, tooltip, card, accordion, progress, badge, avatar. Drawn by Blood, not native controls |
| Layout | present | rows, columns, stacks, grid, `Fill`/`Hug`/`Fixed`, min and max |
| Text shaping, fallback fonts | present, quality unknown | CoreText on the Mac, HarfBuzz on Linux, DirectWrite on Windows (manifest) |
| Right-to-left | partly | `bidi_class`, `bidi_offsets` place the caret. Nothing mirrors a layout |
| Emoji | present | an emoji icon kind; emoji inside text unknown |
| Text input | present | `ui.TextField`: selection, undo, redo, cut, copy, paste; multi-line `v.editor` |
| Input methods | present, unproven | preedit and commit events, `set_ime_cursor`, `CAP_IME` Active. The Linux state was not checked |
| **Secure text field** | **absent** | nothing named secure, password, masked or obscured in `ui` |
| Focus, keyboard | present | Tab order, focus traps, key bindings, focus-visible |
| **Mac menu bar** | **absent** | `ui.Menu` builds and encodes a menu and `EV_MENU` exists, but no host call installs one |
| Context menu | build it yourself | right button arrives in `v.on_input`; `ui.kit.menu_with` draws a menu inside the window. No native menu |
| **Tray, status item** | **absent** | |
| File dialogs | present | `ui.desktop.open_files`, `save_file` (Mac, Windows) |
| Files dropped in | reserved | `CAP_FILE_DROP` |
| Drag inside the window | present | `v.on_drag`, `DragController` |
| Long lists | present | `v.scroll`, `v.list` with `ui.VList` for only the visible rows |
| Images | present | raw RGBA upload; `image` decodes files |
| Animation | present | springs, transitions |
| Dark mode | by hand | `Theme.Dark` or `.Light` set by the app; `ui.app.run` is dark. Nothing reads the system's setting |
| Accent colour | by hand | `ThemeSpec.with_accent`; the system's is not read |
| High-DPI | present | backing scale, UI scale |
| Accessibility | present, unproven | `mac/a11y_mac.m`; Windows links UIA; `linux/a11y_linux.c` exists. Twelve roles: group, grid, scroll view, list, list item, heading, label, button, text field, switch, dialog, embed. No checkbox, radio, tab, menu, slider, image, link or secure field |
| Clipboard | text, files, PNG | no "concealed" type and no expiry, which a password manager needs |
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

### With Blood's `ui`: not compiled

`blood/ui_scout/ui_probe/probes.blood` has all six, written from the
signatures. They stop before the code is looked at:

    $ blood/ui_scout/run.sh ui
    error: package.lock: external dependency needs blood pkg lock

`blood pkg lock --offline` fails with "unable to read sha1 file of ..."
for `ui`'s files (exit 1). With the dependencies removed, the checker
reports 18 names, all in `ui`, and no syntax error. Type errors are still
likely on a first build.

| Probe | Compiled | Ran | What the signatures predict |
|---|---|---|---|
| (a) label and counting button | no: `ui` missing | no | should work |
| (b) text and password field | no: `ui` missing | no | the password will show: no secure field |
| (c) 5,000 rows with search | no: `ui` missing | no | should work; speed unknown |
| (d) menu bar, shortcut, right-click | no: `ui` missing | no | Cmd+N and a drawn right-click menu; no menu bar item |
| (e) second window | no: `ui` missing | no | should work |
| (f) copy | no: `ui` missing | no | should work for plain text |

Size, first frame, idle CPU, memory and accessibility of a `ui` program:
**unknown**.

### With native controls over Blood logic: ran

`blood/ui_scout/native_shell/main.swift` (AppKit) calls the ported modules
through their C seams. This tests the hybrid, not `ui`.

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

`UiState.kt` has 45 screens. `App.kt` adds nine overlays. Marks come from
step 1's signatures, so "drawable" is a prediction.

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
| 1 | Menu bar (File, Vault, Help) | absent |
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
| 1 | Secure fields. Dots could be painted by hand, but other programs' key capture and VoiceOver would still treat it as plain text | Only by laying a real `NSSecureTextField` over Blood's window. `ui` offers no call for that |
| 2 | Accessibility: present but unproven, and short of roles | Not from outside. Blood would have to add roles |
| 3 | Input methods: present but unproven. The Mac app ships Japanese, Korean and Chinese | No. Test it first |
| 4 | macOS 15 and arm64 only | No. It needs a Blood target |
| 5 | Menu bar, tray, session lock, Touch ID, concealed clipboard, URL links | Yes: ordinary AppKit calls beside Blood, through C or `objc` |
| 6 | Signing, sandbox, bundle | Yes, by Xcode's tools. Whether a `ui` program runs in the sandbox is unknown |
| 7 | Localisation | Yes: pass translated text in, as the seams do now |
| 8 | Auto-update | Yes, outside Blood. No updater was found in the Mac app either |

**Can Blood draw into a view we supply?**

- On the Mac, not by any signature found. `ui.Window.adopt` takes a handle
  made by `ui.Window.detach`, not an `NSView` or a Metal layer. Letting the
  host run the event loop (`ExternalPump`) is only reserved.
- `read_pixels` can copy a frame out to show elsewhere, but accessibility
  and input would then be ours to rebuild.
- iOS is closer: `ui.ios.Surface` takes events and draws frames for a host
  view controller. A Mac equivalent is what to ask Blood for.
- There is no ready C "draw a frame, handle an event" interface. One could
  be exported by hand, but on the Mac it has no surface to draw on.

So "Swift hosting a Blood view" is not available today. "Swift widgets
calling Blood logic" is, and it ran.

## 7. For a person to do

1. Decide on the download. It fetches `ui` at v0.0.22 from
   `github.com/anomalyco/blood`:

       cd blood/ui_scout/ui_probe && blood pkg lock

   Then run each of `counter`, `fields`, `rows`, `menus`, `windows`:

       blood run ui_probe.counter

2. In those windows, look at what a program cannot judge: turn VoiceOver
   on (Cmd+F5) and walk the controls; type Japanese into the text field;
   scroll the 5,000 rows.
3. Click through the native shell, and right-click a row. Copy here
   replaces the clipboard:

       blood/ui_scout/run.sh shell

## Files

`blood/ui_scout/`: `run.sh` (repeats everything), `ui_probe/` (never
compiled), `native_shell/`, `rust_core/`, `imports/`. Nothing outside it
and this report was changed.
