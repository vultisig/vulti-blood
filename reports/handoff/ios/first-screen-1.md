# First screen in the iOS simulator, 1 (DRAFT)

2026-12-27, on the Mac, headless (`simctl` only; Simulator.app never opened). Compiler `blood 0.0.23 (#a6b7e1c4)`; toolkit clone at `a350b25c`; Xcode's iphonesimulator SDK, runtime iOS 27.2; a simulator of my own, "BloodIOS-first" (iPhone 17), UDID `26781C69-E448-45B8-B5D5-4608276DE471`, shut down, not deleted. Nothing committed or pushed. Everything was built in `/private/tmp/claude-501/s/190793729218/scratchpad/ios-first/`.

## Answer

- **The toolkit's Objective-C compiles for the simulator with no error and no warning** (`-Wall -Wextra`): `ios/BloodViewController.m`, `mac/metal_mac.m`, and `ui_system.h` included into the host.
- **The smallest program does not link against the toolkit's iOS host as it is: one name is missing, `blood_ui_field_offsets`.** With that one body added (6 lines, the Mac shell's, over the same renderer) it links, launches and draws.
- **The real app's first screen is in the simulator**, light and dark, with a test folder in the app's container and software keys. It needed: an iOS entry in place of `main.blood` (a copy of `android/ui_shell/entry.blood`, cut down), and three more bodies in the host (`blood_ui_image`, `blood_ui_image_release`, `blood_ui_system_set`). **No stub that answers 0 was written.**
- **The 39 unresolved names are the desktop loop's, not the app's.** With an iOS entry instead of `main.blood` the archive asks for 8 `blood_ui_*` names, not 39.
- Nothing was tapped or typed: I was not to drive a screen, and `simctl` cannot tap. So only the first frame of each is shown.

## 1. The smallest program

`first-screen-1/probe/`: `probe.blood` (40 lines: a title, two lines, a button; the four `blood_ios_*` exports the host's `BloodApp.h` wants), `package.blood`, `workspace.blood`, `main.m`, `Info.plist`. The toolkit has no iOS example and no build instructions for iOS; the only description is the comment in `BloodViewController.h` and the link command inside `ios_surface_tests.blood`.

```sh
export PATH=/Users/dev/Dev/Vulti/blood-out/all-0.0.23:$PATH BLOOD_STD_STORE=<vb-ios/std>
# workspace: pkg/abi, pkg/ui, pkg/verify copied from the clone at a350b25c, and probe/
nice -n 15 blood build probe --target ios-sim-arm64 --emit staticlib --emit-header BloodApp.h -o probe.a     # 3 s, 3.7 MB, 106 objects
nice -n 15 xcrun -sdk iphonesimulator clang -target arm64-apple-ios17.4-simulator -std=c23 -fobjc-arc -Wall -Wextra -O1 \
  -I. -I$UI -I$UI/ios -I$UI/mac main.m $UI/ios/BloodViewController.m $UI/mac/metal_mac.m probe.a \
  -framework UIKit -framework Metal -framework QuartzCore -framework CoreText -framework CoreGraphics -framework ImageIO \
  -framework UniformTypeIdentifiers -framework CoreVideo -framework IOSurface -framework Foundation -o probe.bin
```

The Blood build passed at the first try. The link, whole:

```
Undefined symbols for architecture arm64:
  "_blood_ui_field_offsets", referenced from:
      _blood$ui_ui.engine.LiveHostText_17d1a401172030931be2fe02b1fbd63952455e$276a3a7b43a57046d8b4cd10f175047c in probe.a[43](oa166c269d3c35200cf072cc7cc542ed2577064760d16f763110f7f38cd69bb7a.o)
      _blood$ui_ui.engine.LiveMeasureTextHost_62bc98ba2519b6284ad167a82879e82$6dc65dbb8b6406b0e554f46d5dc68b5f in probe.a[52](oea3e2257c15fc90c184cded45c89798f46d50b577fec6bb4716acfd6956a6023.o)
ld: symbol(s) not found for architecture arm64
clang: error: linker command failed with exit code 1 (use -v to see invocation)
```

Added, in a scratch copy of the host (`first-screen-1/host-proposal.patch`): `blood_ui_field_offsets` over `ui_metal_field_offsets`. Then the link passes with no output.

Bundle: `Probe.app` with `Info.plist` (`org.vulti.blood.probe`, "Vulti Blood Probe"), `codesign -s - --force`, `simctl install`, `simctl launch`, `simctl io <udid> screenshot`.

**First launch: refused by iOS**, the home screen stayed. From the log, whole:

```
(UIKitCore) failure in void _UIApplicationEvaluateRuntimeIssueForNoSceneLifecycleAdoption(void)_block_invoke (UIApplication_RuntimeIssues.m:106) : Application failed to launch: UIScene life cycle is required for apps built with this SDK. See "Transitioning to the UIKit scene-based life cycle" in the UIKit documentation for more information on migration.
```

That was my `main.m` (a window made in the app delegate), not the toolkit. With a scene delegate and `UIApplicationSceneManifest` in `Info.plist` it launches. **`ios/ui_shell` must use the scene life cycle.** One line stays in the log and does no harm: `Info.plist contained no UIScene configuration dictionary (looking for configuration named "Default")` (the delegate class is given in code).

Pictures: `2-probe-first-frame-no-background.png` (my first probe drew no background: dark text on the black the layer clears to; the button's box is there), `3-probe.png` (with a white root: title, two lines, "Tap me"; the host carried the root's colour behind the status bar and the home indicator, as its code says).

Seen in the log: Metal compiles the shaders from source at launch; the first "Metal Compiling Shader" took about 1.1 s in the simulator (`ios-5` of the plan).

## 2. The real app

What stood between `app.main` and the iOS host:

1. **`main.blood` is the desktop's loop** (`ui.app.Runner`, menus, windows). The iOS host calls four exports instead. `first-screen-1/app/ios-entry.blood` takes `main.blood`'s place: `android/ui_shell/entry.blood` with `ui.ios.Surface`, the names `blood_ios_*`, and without what the workspace's toolkit (pin `93b6799b`) does not have: `send_with` (here `ui.dispatch_with`), `View.within` and insets (the host keeps the view inside the safe area), `route_text_with` and `typing()` (so **nothing typed arrives**), `REQ_BACK`. `core/real_app.blood` and `core/watched.blood` removed, as Android's script does. `package.blood`: no `entry`, `"blood_ios_*"` in `symbols`.
2. **Where the app's folder comes from.** The toolkit's host gives `blood_ios_open` the bytes of its snapshot file and nothing else. STAND-IN in `app/main.m`: it writes the folder, the language and `light` or `dark`, a line each, into that file before it makes the view; the entry reads them as Android's reads `begun`. The real host needs a proper way (an argument of `open`, or a call of its own).
3. **Four names the host lacks** (next section). All four are shared code; none is a stub of mine.

```sh
cp -R <vb-ios/w> w2; cd w2          # then app/main.blood, app/package.blood as above; two files removed
nice -n 15 blood build vulti_app --target ios-sim-arm64 --emit staticlib --emit-header BloodApp.h -o app.a   # 15.8 s, 30.9 MB, 279 objects; passed at the first try
sh first-screen-1/app/build.sh      # clang as for the probe, with the host copy; no error, no warning; binary 17.6 MB
```

Bundle `org.vulti.blood.probe.app`, "Vulti Blood Probe App", ad-hoc. Folder: `<container>/Library/Application Support/test-vault` (after the runs it holds `test-key` and `settings/help.seen.howItWorks`, written by the app itself; no vault).

Pictures:
- `4-app-first-launch-how-it-works.png`: the very first launch, the "How Vulti works" sheet over the lock screen, its two drawings, "Got it". (The "◀ Vulti Blood Probe" in the status bar is iOS's own, because the probe was in front when I launched it.)
- `5-app-first-screen-light.png`, `6-app-first-screen-dark.png` (launched with `SIMCTL_CHILD_VB_DARK=1`): shield, "VULTI", the line under it with its "?", "Scan", "Add vault", "software key" on top, the home screen's 40-point grid (the app's own, `screens/way_in.blood`).

What a person sees that is not right yet:
- **"? (?)" at the bottom**: the version and build are unknown to the stand-in host (`app.host.Desk`).
- The content stops at the safe area; above and below it there is only the root's colour (the plan's insets).
- The grid is much stronger in dark than in light. Whether it is so on the Mac too I did not compare.
- English only: no `words/` folder was put into the test folder.

## 3. The 39 names

Measured: `nm` of the archive with the iOS entry leaves **8** `blood_ui_*` names undefined: `a11y_update`, `field_offsets`, `font_metrics`, `image`, `image_release`, `measure_text`, `present_frame`, `system_set`. The other 31 of the 39 are reached only through `main.blood`'s desktop loop. "Needed" below says which are of the 8.

| `blood_ui_` | Class | Needed with an iOS entry | Note |
|---|---|---|---|
| `a11y_update` | iOS host has it | yes | |
| `font_metrics` | iOS host has it | yes | |
| `measure_text` | iOS host has it | yes | |
| `present_frame` | iOS host has it | yes | it logs "image uploads unavailable" when a frame has images, and then passes them to the renderer all the same |
| `set_ime_cursor` | iOS host has it | no | |
| `toggle_fullscreen` | iOS host has it (answers 0) | no | meaningless on iOS |
| `field_offsets` | shared renderer code, compiles for iOS | yes | PROPOSAL in the patch; linked and run (the probe and the app draw text through it) |
| `image` | shared renderer code, compiles for iOS | yes | PROPOSAL in the patch; linked; no uploaded picture was on the screens I saw, so not seen working |
| `image_release` | shared renderer code, compiles for iOS | yes | the same |
| `system_set` | shared code (`ui_system.h`), compiles for iOS | yes | PROPOSAL: one `#include`; the header's own stubs answer for the native half. Pictures from bytes (`UI_SYS_PICTURE`) are answered in the header on every platform |
| `system_get` | shared code (`ui_system.h`), compiles for iOS | no | comes with the same `#include`; look, idle time and date size answer "cannot" |
| `font` | renderer has the body (`ui_metal_register_face`); wrapper not written | no | not tried |
| `gpu_fence` | renderer has the body (`ui_metal_gpu_fence`); wrapper not written | no | not tried |
| `clipboard_read` | missing, needs writing | no | `UIPasteboard` |
| `clipboard_write` | missing, needs writing | no | `UIPasteboard` |
| `clipboard_write_secret` | missing, needs writing | no | `UIPasteboard`, local only, with an expiry |
| `clipboard_forget` | missing, needs writing | no | |
| `ime_commit` | missing, needs writing | no | typing; the host sends typed text with the event, the desktop surface asks for it by this call |
| `ime_preedit` | missing, needs writing | no | marked text |
| `now_ns` | missing, needs writing | no | one line; must be the clock of the events (`CACurrentMediaTime`) |
| `capabilities` | missing, needs writing | no | which bits iOS has is a decision |
| `window_display` | missing, needs writing | no | the screen's size, scale, refresh rate |
| `set_theme` | missing, needs writing | no | light or dark for what UIKit draws (keyboard, menus) |
| `set_screen_share_private` | missing, needs writing | no | iOS has no window flag for it; needs a decision |
| `open` | meaningless on iOS (answer 0) | no | UIKit makes the view; the host calls `blood_ios_open` |
| `close` | meaningless on iOS (answer 0) | no | |
| `poll` | meaningless on iOS (answer 0) | no | the events come by `blood_ios_event` |
| `poll_live` | meaningless on iOS (answer 0) | no | |
| `wait` | meaningless on iOS (answer 0) | no | |
| `watch_fd` | meaningless on iOS (answer 0) | no | wakes the desktop loop; the entry asks for a frame instead |
| `rearm_fd` | meaningless on iOS (answer 0) | no | |
| `unwatch_fd` | meaningless on iOS (answer 0) | no | |
| `set_title` | meaningless on iOS (answer 0) | no | |
| `set_visible` | meaningless on iOS (answer 0) | no | |
| `set_window_level` | meaningless on iOS (answer 0) | no | |
| `set_logical_size` | meaningless on iOS (answer 0) | no | |
| `set_min_size` | meaningless on iOS (answer 0) | no | |
| `set_panel_origin` | meaningless on iOS (answer 0) | no | |
| `set_overlay_hits` | meaningless on iOS (answer 0) | no | |

6 the host has, 5 shared and shown to compile and link, 2 shared but not tried, 11 to write, 15 meaningless. The archive holds no AppKit object (`nm` finds no `NSApplication`, `NSWindow`): the toolkit's Mac sources are not compiled into an iOS archive.

## For the cloud session

- `host-proposal.patch` (against `pkg/ui/ios/BloodViewController.m` at `a350b25c`; needs `-I pkg/ui`): 3 bodies and one `#include`. A proposal; the first of them is needed by every program.
- `app/ios-entry.blood`: a proposal and a probe, for the toolkit as pinned. On `vulti/ui-ios` the Android entry's fuller shape applies.
- The scene life cycle is required by this SDK.
- `blood build ... --emit staticlib --emit-header BloodApp.h` writes the header the host imports; its `blood_ios_event` has `const uint8_t *text_ptr, size_t text_len` where the host passes `text.bytes, text.length`: it compiles as it is.

## What I did not do

- No tap, no typing, no scrolling, no keyboard, no VoiceOver: only first frames. "Got it" and "Add vault" were never pressed.
- No iPhone Duo, no iPad, no other size; no device build (`ios-arm64` was not linked), nothing signed beyond ad-hoc.
- No timing beyond the one log line on shaders; no comparison with the Mac's pictures.
- `font`, `gpu_fence` and the 11 missing bodies: not written. Uploaded pictures: linked, not seen.
- The probe used the toolkit at `a350b25c`, the app the workspace's pin `93b6799b`; `pkg/ui/ios` is the same in both, `mac/metal_mac.m` was taken from each.
- `__getdirentries64` is in the app's archive (the plan's point); the simulator does not mind.
