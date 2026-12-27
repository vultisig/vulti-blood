# The demo in the browser

2026-12-27, decision 49. A page with a laptop, a phone and a watch, and a second phone if the visitor presses **Add a phone**. The laptop and each phone run the Blood app's own code (`blood/ui_app`), built to WebAssembly; the watch is a sketch. **A demo, not the product. No cryptographer has reviewed it, and nothing is claimed for constant time or for wiping in a browser:** a browser compiles wasm as it likes and may copy its memory.

Open `web-demo/page/` from any web server (not as a file). Pictures: `hand-code.png`, `hand-code-asked.png`, `guide-dark-step-5.png`, `guide-phone-step-8.png`, `picture-hiding.png`, `three-second-code.png`, `three-login-on-all.png`, `small-phone-2.png`.

**Built from** main at `f66c038` and the toolkit at `e63e3896`. No patch of the app is in it.

## Can the compiler do it

Yes, unchanged: Blood 0.0.23 as released has `wasm32-wasip1` and `wasm32-unknown-unknown`. One thread; no clock, random numbers or files of its own, which the page gives. clang 18 and wasm-ld of this machine were enough. Only the compiler was downloaded (checksum compared).

## What runs, and what is a stand-in

| | |
|---|---|
| The app: its state, screens, jobs, work, protocol, QR maker and reader | as it is, two or three copies in one module |
| The core's cryptography | as it is, not changed; random bytes from `crypto.getRandomValues` |
| `sin`, `cos`, `exp`, `pow` and the like, for the picture key | the browser's `Math`. Not compared with a Mac's: a picture made here was read here, not elsewhere |
| Files, clipboard | STAND-IN: the app's own for its tests (`Memory`, `Scrap`). What is copied goes to the visitor's clipboard too; see "The clipboard" |
| Device keys, Touch ID | STAND-IN: keys in the page's memory; the check always says yes and shows a small picture |
| The network | STAND-IN: `bus.blood`, written after `Road`'s contract; frames as the app seals them |
| Camera | STAND-IN: the other device's code is drawn as a PNG by the app and read out of its pixels by the app. Photos, sharing, breach check, help from the web: not there |
| Panels | STAND-IN: Save keeps the file in memory, Choose image gives the last one back |
| Jobs | one at a time on the module's only thread, but for the key hidden in a picture |
| Text | the visitor's system font. Where the app measures a text itself the toolkit guesses 7.8 points a letter, so some are cut too early ("amber.e…") |
| Symbols | drawn by hand for the demo: Apple's may not be used here |
| The watch | A SKETCH after the Swift watch app at `3f6bfc16`: help the phone unlock, Ready, Unlocked, Code sent. No key, no message, nothing waits for it. That app never shows a code, so the sketch does not |

**The module runs in a worker,** one for all devices: they share the bus and the memory, and three would take three times the memory. It draws on canvases that belong to it, so the page itself is never held up. A key hidden in a picture is computed in a second worker, on a copy of the module's memory that is let go of afterwards (`helper.js`): it returns pixels and nothing else, so nothing has to be put together again. The app goes on meanwhile and shows its own progress.

The faint grid behind the first page is the app's own (`lattice`, `way_in.blood`), as in the Swift app: no seams of the drawing.

The phone shows the **Mac** app's screens at 390 by 760 points, not the iPhone app. The page says so.

## The second phone

**Add a phone**, under the watch (on a small screen under the device), starts one more copy of the app on the same bus, called "Phone 2". Two phones at most. Wide: all in a row, and below about 1300 points Phone 2 and the watch go under the others. Small: the tabs get "Phone 2". The guide has one step more, after its nine, "if you like".

- **Which phone holds up to a code:** the page offers the button to the device the app's screen asks for ("your other device", "the new device"). One that is open and must scan gets "Lock it and hold up to …", for the app reads a code only where it is locked.
- **Remove Phone 2** locks it, lets its jobs end and takes it away with its files and keys, as if it were lost. The app does not know that: the vault still counts three, the two others open it, and Settings then offers "Replaces a lost device", which works with a phone added anew.

What the app refuses, in its own words:
- A new phone that scans the first code of Add device, which is for the vault's other device: "No vault on this device". The laptop waits on, and the page does not offer that button.
- A vault holds three devices. With three, Add device only replaces one.

It refused nothing else of what was asked for.

## Checked

`node web-demo/test.cjs`, Chromium 159, headless, on Linux: 135 checks, 0 bad; with `LONG=only` 20 more, 0 bad. Nine visits:

- **By mouse and keyboard** on the canvases: a vault on two devices, the phone dragged over the code, an emergency code made, saved and checked, two logins typed, there on the phone, search, lock, Get, the 2FA code joined from both halves (the same as RFC 6238 by the browser's own HMAC), the laptop unlocked by the phone, Restart demo.
- **Made on three devices at once** ("This computer and two phones"): the first phone by its button, the second dragged; each linked to both others; a login of the laptop on both phones, one of Phone 2 on the others; then laptop and Phone, laptop and Phone 2, Phone and Phone 2, and Phone 2 and laptop open it, the third staying locked each time. Remove; the two left open it; added again, it knows nothing of the vault.
- **A third device later**, through Settings, Add device, Phone 2 added with the keyboard: it gets the login that was there, a new one reaches both others, three pairs open the vault. Then Phone 2 is removed, and a new one takes the lost one's place with both logins.
- **By "Show me"**, the nine steps and the optional one, wide and dark; and on a phone's screen (390 by 844, touch).
- **By finger** (taps and a swipe sent to Chromium, no real phone): the vault made, the keyboard up for a field and not for a button, a page of the app moved.
- **By what a screen reader has alone:** the page's real buttons and the keyboard, from Add vault to a login that arrives on the phone. The place is never lost, a field says its name and text, a secret holds dots, a switch says its state, what happens is told, Escape and Tab lead out.
- **A key hidden in a picture**, and it is on the phone too. **Copy password:** on the clipboard for its minute, then gone.
- In each: 10 requests while loading, all to its own folder, **none afterwards**; nothing in the browser's storage; no error; the page's own words and buttons on no screen. The page's content policy forbids other addresses to the page itself; a worker is bound by the server's headers only, so a site should send the same policy as a header.

By hand once: Card, ID, Wi-Fi, import, Settings, Password health, Inbox and Files open without an error, and a picture key was saved and checked. xchacha and p256 alone, in node and Chromium: 74 checks each, 0 wrong.

## Size and speed

`node web-demo/measure.cjs`, the same machine (4 cores, 2.3 GHz Xeon, no graphics card), server on it too.

| | |
|---|---|
| `demo.wasm` | 8,172,659 bytes; gzip 3,178,042; **brotli 2,205,222** |
| the seven files of the page | 75107 bytes, 27744 with gzip |
| page start to first picture of all three | 133 to 160 ms, 5 visits (no network in it) |
| all three made and drawn anew | median 1.6 ms, 95 % 2.1, worst 2.9 |
| **with the second phone**, one vault on three | median 2.3 ms, 95 % 13.7, worst 967: I take the slow ones for the stand-still below, for it was measured 4 s after the third device came |
| that at each refresh, 3 s | 60 frames a second; with the second phone 60 too |
| at rest | 0 frames; 1.9 % of one core, 2.6 with the second phone, from looking for the other device 5 times a second |
| memory of the module | 69 MiB after five steps; **84 MiB with the second phone** after all ten; 224 MiB after a picture key, and a copy beside it while it is made |

`--opt 3` is 12.4 MB raw. From Create vault to the code: 45 to 48 ms at `z`, 34 to 37 at 3; from the scan to both devices ready: 299 to 306 against 281 to 285 (5 runs each). Nobody feels that, so `z` it is. The stand-stills below are about 15 % shorter at 3.

**What takes long.** The page itself never waits: longest gap 14 ms, measured while a key was hidden.
- A key in a picture: 41 to 87 s here; this machine's speed varies (the page before this one 69 s, this one 42, in one go). The app shows its progress, 18 to 30 frames a second; **in the 87 s run 4, and the test's check for more than 10 failed that once**. The Mac needed 5 s (`screens-mac.md`).
- The three devices, not the page, stand still for about 0.95 s each after the first login and about 0.5 s after an unlock: one thread. I take it for the store that Get uses, by when it comes; not profiled.

## The clipboard

The app asks that a secret be taken off again after 60 seconds, and the page does it (seen in Chromium). It leaves the clipboard alone when something else was copied in the page since, or when the visitor was away from the page meanwhile: the page may not look what is there, and it may be theirs. **So a visitor who copies and goes to another window keeps the made-up password on the clipboard.** Where a browser refuses to write without a press, as Safari and Firefox may, it stays too; not seen.

## Faults of the app seen here

Not changed here, and in main's source at the time of the build. **No picture of the Blood app on a Mac exists to compare with:** those under `reference/` are the Swift app's, `frames.py` compares with those too, and `screens-mac.md` says that the window is kept out of captures and none was tried. So they are judged by the app's source, by the toolkit's frame records, which are made before anything is drawn, and by the Metal host's source.

| | Why it is not the demo's drawing |
|---|---|
| 1. Locked home: neither the Get field's hint nor what is typed is seen | `way_in.blood:62`, `get_field`: no `h`, so the toolkit's 34 points, less 18 above and 18 below. The text's box in the record is 0 high and its clip empty, and the Metal host leaves out a text whose box is not over 1 high (`metal_mac.m:3736`). The Swift's text there is 20 high, its Get button 60 (`frames/home-locked.tsv`) |
| 2. The same page: Get, disabled, has no capsule | `look.button` makes it with `text_box`; the toolkit paints no ground for a text (`gpu/encode.blood`, `has_surface`) |
| 3. The list's round Add button has no plus | `list.blood:79`: the button is `overlay`, the sign is not. The Metal host draws all that is not overlay in a pass before it (`encode_frame_passes`), as the demo does |
| 4. An entry's page: "Shared" twice, over itself | MENDED in main by `786e740`, and in this build |

Sent to the sessions whose files they are. Mended there, they go with the next build.

## Not checked

A real screen reader (the eleven faults of `a11y.md` are mended, and looked at in Chromium's accessibility tree alone), input methods, slow networks, languages but English, files and notes beyond opening their pages.

## Needs a Mac

Safari, Firefox and a real phone. Nothing is installed but, if wanted, Playwright's own browsers.

1. `cd web-demo/page && python3 -m http.server 8088 --bind 127.0.0.1`, then http://127.0.0.1:8088/ in Safari and in Firefox. A phone needs https or `localhost`: random numbers and clipboard are there only then.
2. By eye, in each: three devices within a second or two; text sharp and whole, none over its button; "Show me" through all nine steps; the phone dragged by its edge onto the laptop's code; typing, Backspace, arrows, Command-A and paste in a field; the wheel in Settings; light and dark; a narrow window shows one device.
3. "Make key", "Picture", any picture: the app says "Hiding the key in your picture", the ring turns, "Restart demo" answers meanwhile. Note the time.
4. Copy password on an entry's page: does it say "Copied, for 60 seconds"? Paste elsewhere at once; again, stay on the page for a minute, then paste: is it gone?
5. In the developer tools' network list, "disable cache" on: 10 requests while loading, none later, Restart demo included.
6. With Playwright's browsers there: `BROWSER=webkit node web-demo/test.cjs /tmp/webkit` and `BROWSER=firefox node web-demo/test.cjs /tmp/firefox` (make the folders first). Written for them, **run in Chromium alone so far**: a failure may be the test's.
7. VoiceOver: can the laptop's vault be made by it alone?

If it says "This browser could not start the demo", send the console's line.

## Build it

```sh
. <env of Blood 0.0.23>; export BLOOD_SRC=<vultisig/blood at the PIN> BLOOD_STD_STORE=<its std>
web-demo/build.sh <a folder for the workspace>        # writes web-demo/page/demo.wasm
node web-demo/test.cjs [folder for pictures]           # LONG=only: the picture key and the clipboard, two minutes
```

`web-demo/blood/web` and `web-demo/blood/page` are put into the build's copy of the app; `blood/ui_app` is not touched.

## For the site, on the owner's word

Copy `web-demo/page/` to the site as `demo/`, let the server send `.wasm` as `application/wasm` and with brotli, and beside the other button:

```html
<a class="btn" href="demo/">Try Demo App Now</a>
```

A link, so nothing of the demo loads with the landing page.
