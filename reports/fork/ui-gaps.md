# Blood-drawn UI on Mac, iPhone, Apple Watch, Android and Wear OS: what is missing

Written 2026-12-25. Everything here comes from reading source. Nothing was
built or run for this report, on any device. Three read-only investigations
fed it:

- Blood's UI toolkit (`pkg/ui`) at the fork's base, `dev` = 589866c1.
- Vulti's apps at `vultisig/vulti` branch `align-core`, 3f6bfc1.
- This project's earlier Blood UI prototype (`reports/phase-5/`), which ran on
  one Apple Silicon Mac only, with the released 0.0.22 toolkit.

Counts of Vulti code are grep and line counts, not audited feature lists.

## Conclusion

Blood-drawn screens are worth pursuing for the main app on Mac, iPhone and
Android phone, inside a thin native shell. They are not worth pursuing on
either watch, and the system extensions stay native whatever draws the main
screens.

The evidence still missing is a person using Blood-drawn screens with
VoiceOver, TalkBack and a Japanese keyboard. That should be gathered on three
screens before anything larger is ported.

## Correction to `reports/archive/early/fork-targets.md`

That list says Blood has no UI surface for Android. It has one, and the
released 0.0.22 already includes it; the release's guide (`docs/guide/ui.md`)
omits it. A new Android surface is therefore not needed. Surfaces for the two
watches are still absent.

## What Vulti's UI is today

| Platform | Framework | UI code | Screens |
|---|---|---|---|
| Mac and iPhone | SwiftUI, one shared codebase (`apple/Shared/UI`) | about 13,100 lines of views, 5,400 of models | 33 top-level states, 157 views |
| Android phone | Compose, Material 3 | about 10,600 lines of screens, 9,800 of controller and integration | 61 screens |
| Apple Watch | SwiftUI | 359 lines | one |
| Wear OS | ordinary Compose, not Wear Compose | 484 lines | one |

- There is no iPad app: iPhone only, portrait only.
- Neither watch app holds vault data. Each is a one-screen co-signer.
- Eleven languages ship, including Japanese, Korean and Chinese; no
  right-to-left language. Strings are in `i18n/words/*.json` behind the app's
  own lookup, so a new UI layer could reuse them.
- Custom drawing is light (QR art, a background lattice, a share graph, a
  one-time-code ring). The hard screen is the note editor: 1,400 lines on
  Apple's text engine with hidden Markdown marks, tickable boxes and inline
  pictures.

## What Blood's toolkit has today

On every platform Blood draws all controls itself on the GPU. The only native
widget on screen is Android's focused text field.

| Platform | Surface | Size | State |
|---|---|---|---|
| Mac | Own AppKit window, Metal renderer | about 21,000 lines native | Most complete |
| iPhone | One view with a Metal layer, driven by a view controller the app embeds | about 1,000 lines | Thin |
| Android phone | Embeddable view, Vulkan, own render thread; API 28+, arm64 only | about 1,900 lines of Java plus a C host | Strongest mobile host |
| Apple Watch | None | | Cannot reuse the iPhone surface |
| Wear OS | None specific | | The Android view might run; untested |

There is no sample Xcode or Gradle project for either phone, and the shipped
examples run on desktop only.

## Where Blood cannot draw

- **Apple Watch.** The iPhone surface needs `UIView`, `UITextField`,
  `UIViewController` and `UITouch`, all marked unavailable on watchOS, and the
  watch SDK has no Metal framework. Third-party code cannot draw its own
  frames there. With 359 lines at stake there is nothing to gain.
- **AutoFill and passkey extensions** (Mac and iPhone). Separate processes
  with their own small UI, 12 views in all. Whether the toolkit runs inside an
  extension is unproven. On Android the autofill suggestions are drawn by the
  system from `RemoteViews`, not by the app.
- **Anything the system requires as a native class, bundle or manifest
  entry:** the Safari and Share extensions, the two Mac helper programs, the
  login item, Android's services, receivers and translucent activities, link
  and document-type registrations, the embedded watch app.

## Gaps to fill, by platform

"Fork" means a change to Blood's toolkit. "Shell" means native code in the
app beside the Blood screens, most of which Vulti already has in Swift or
Kotlin.

### Mac

| Gap | Where | Notes |
|---|---|---|
| Secure password field: secure keyboard input, wipeable buffers | Fork | First. A shown password is copied into text and accessibility buffers that cannot be wiped. The prototype's workaround (a native field over the window) needed a copy of Blood's event loop, re-synced at every Blood update |
| App-defined menu items, right-click, status item | Fork | The menu bar is fixed and English; right-click never reaches the app |
| System dark mode, reduce motion, contrast | Fork | The capability flag is reserved, not implemented |
| File drop in, drag out, incoming links | Fork | A comment says drop is wired; no such code exists |
| Accessibility roles and actions | Fork | Twelve roles; no checkbox, radio, tab, slider, link or secure field. Actions are press and focus only. Only visible rows are in the tree |
| Embedding native views (camera, note editor) | Fork | Works today only through the workaround above |
| Touch ID, Secure Enclave, concealed expiring clipboard | Shell | Blood's keychain binding has no access-control options |
| App bundle, signing, sandbox | Not determined | Nothing found under `pkg/ui` |

Also open from the prototype: memory sat at about 400 MB while a one-time
code ticked and did not fall (65 to 76 MB idle). Unexplained.

### iPhone

| Gap | Where | Notes |
|---|---|---|
| Scroll momentum, horizontal scroll, pinch | Fork | Scrolling stops when the finger lifts |
| Multi-line text | Fork | The surface rejects multi-line and read-only fields |
| Selection handles, loupe, edit menu | Fork | The real text field has zero size |
| Secure entry and username/password hints | Fork | One fixed keyboard; autocorrect off for every field |
| System text size, more VoiceOver traits, focus | Fork | Five traits; no header, text field or adjustable |
| Safe-area insets passed to the app, system dark mode | Fork | |
| Images | Fork | Logs "image uploads unavailable" |
| A channel for native code to pass results in | Fork | Android has one (`postEvent`); iPhone does not |
| File protection on the saved state snapshot | Fork | Written atomically with no protection class. A security fix regardless |
| Face ID, camera, pickers, share sheet, notifications, links | Shell | |

### Android phone

| Gap | Where | Notes |
|---|---|---|
| Autofill hints on fields; email and phone keyboards | Fork | Only the focused field exists as a native view, so filling username and password together is unlikely |
| Dark-mode reporting, slider ranges, TalkBack announcements | Fork | The rest of the TalkBack bridge is the fullest of the three |
| x86_64 build | Fork (compiler) | Vulti ships one; Blood has arm64 only |
| Biometrics, keystore, camera, screenshot block, pickers | Shell | Results come in through the existing event channel |

### Wear OS

Possible in principle, not recommended. It would need crown input (the view
reads a different scroll axis), round-screen layout and a 32-bit target, to
replace 484 lines.

## The two hardest pieces everywhere

1. **The note editor.** Blood has no multi-line text on iPhone, and nothing
   like hidden marks or inline pictures anywhere.
2. **Input methods for Japanese, Korean and Chinese.** The Mac code exists and
   has never been tried by anyone. Linux has none under Wayland.

## Suggested order

1. Fork: secure field on Mac and iPhone.
2. Fork: iPhone basics (momentum, multi-line, selection, insets, text size).
3. Fork: Mac shell items (menus, right-click, appearance, drop).
4. Fork: accessibility roles and actions on Mac and iPhone.
5. Trial: unlock, list and entry detail on Mac, iPhone and Android, used by a
   person with VoiceOver, TalkBack and a Japanese keyboard. Decide from that.
6. Leave native: both watches, every extension, and the note editor until the
   toolkit has multi-line text on all three.

## What this buys, and what it costs

- **Gain:** one set of screens for Mac, iPhone and Android in place of two
  (SwiftUI and Compose), and possibly Windows and Linux later.
- **No line savings on one platform:** the Mac prototype came to 1,445 lines
  against 1,743 in SwiftUI with features missing; its report expects parity
  when complete.
- **Cost:** toolkit patches to carry on a fork whose base moves fast
  (`pkg/ui` had 105 commits between the 0.0.22 tag and `dev`), and upstream
  takes no outside pull requests.

## Not determined

- Behaviour on any real device, including screen-reader quality.
- Whether the toolkit can run inside an app extension.
- App Store and Play acceptance of a GPU-drawn password manager.
- Frame times while scrolling: the toolkit does not report them.
- Whether Blood's Android view runs acceptably on a watch.

## Noticed in the Rust-side apps (nothing changed)

- `docs/SPEC.md` section 10.6 "Not built" is stale: it lists the Mac Safari
  extension, Android fill in native apps, Android card fill and the watch
  apps, all of which have source.
- No screenshot or screen-recording block was found on iPhone or Mac, only
  the iPhone app-switcher cover. Android sets its secure flag by default.
