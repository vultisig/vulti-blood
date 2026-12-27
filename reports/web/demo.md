# The demo in the browser

2026-12-27, decision 49. A page with a laptop, a phone and a watch. The laptop and the phone each run the Blood app's own code (`blood/ui_app`), built to WebAssembly; the watch is a sketch. **A demo, not the product. No cryptographer has reviewed it, and nothing is claimed for constant time or for wiping in a browser:** a browser compiles wasm as it likes and may copy its memory.

Open `web-demo/page/` from any web server (not as a file). Pictures: `hand-code.png`, `hand-code-asked.png`, `guide-dark-step-5.png`, `guide-phone-step-8.png`.

**Built from** main at `b194b8d` and the toolkit at `e63e3896`. No patch of the app is in it.

## Can the compiler do it

Yes, unchanged: Blood 0.0.23 as released has `wasm32-wasip1` and `wasm32-unknown-unknown`. One thread; no clock, random numbers or files of its own, which the page gives. clang 18 and wasm-ld of this machine were enough. Only the compiler was downloaded (checksum compared).

## What runs, and what is a stand-in

| | |
|---|---|
| The app: its state, screens, jobs, work, protocol, QR maker and reader | as it is, two copies in one module |
| The core's cryptography | as it is, not changed; random bytes from `crypto.getRandomValues` |
| `sin`, `cos`, `exp`, `pow` and the like, for the picture key | the browser's `Math`. Not compared with a Mac's: a picture made here was read here, not elsewhere |
| Files, clipboard | STAND-IN: the app's own for its tests (`Memory`, `Scrap`). What is copied also goes to the visitor's clipboard, and is **not** cleared after 60 seconds |
| Device keys, Touch ID | STAND-IN: keys in the page's memory; the check always says yes and shows a small picture |
| The network | STAND-IN: `bus.blood`, written after `Road`'s contract; frames as the app seals them |
| Camera | STAND-IN: the other device's code is drawn as a PNG by the app and read out of its pixels by the app. Photos, sharing, breach check, help from the web: not there |
| Panels | STAND-IN: Save keeps the file in memory, Choose image gives the last one back |
| Jobs | one at a time on the page's only thread |
| Text | the visitor's system font. Where the app measures a text itself the toolkit guesses 7.8 points a letter, so some are cut too early ("amber.e…") |
| Symbols | drawn by hand for the demo: Apple's may not be used here |
| The watch | A SKETCH after the Swift watch app at `3f6bfc16`: help the phone unlock, Ready, Unlocked, Code sent. No key, no message, nothing waits for it. That app never shows a code, so the sketch does not |

One module holds all three devices: a second copy would be another 8 MB of code to compile, and they share the bus.

The phone shows the **Mac** app's screens at 390 by 760 points, not the iPhone app. The page says so.

## Checked

`node web-demo/test.cjs`, Chromium 159, headless, on Linux: 51 checks, 0 bad. Three visits:

- **By mouse and keyboard** on the canvases: a vault on two devices, the phone dragged over the code, an emergency code made, saved and checked, two logins typed, there on the phone, search, lock, Get, the 2FA code joined from both halves (the same as RFC 6238 by the browser's own HMAC), the laptop unlocked by the phone, Restart demo.
- **By "Show me"**, all nine steps, wide and dark; and on a phone's screen (390 by 844, touch).
- In each: 6 requests while loading, all to its own folder, **none afterwards**; nothing in the browser's storage; no error. The page's content policy forbids other addresses as well.

By hand once: Card, ID, Wi-Fi, import, Settings, Password health, Inbox and Files open without an error, and the picture key was made, saved and checked. xchacha and p256 alone, in node and Chromium: 74 checks each, 0 wrong.

## Size and speed

`node web-demo/measure.cjs`, the same machine (4 cores, 2.3 GHz Xeon, no graphics card), server on it too.

| | |
|---|---|
| `demo.wasm` | 8,134,298 bytes; gzip 3,162,542; **brotli 2,194,316** |
| the other five files | 54,769 bytes, 20,555 with gzip |
| page start to first picture of all three | 136 to 156 ms, 5 visits (no network in it) |
| all three made and drawn anew | median 1.7 ms, 95 % 2.3, worst 5.3 |
| that at each refresh, 3 s | 60 frames a second |
| at rest | 0 frames; 2 % of one core, from looking for the other device 5 times a second |
| memory of the module | 69 MiB after five steps; 357 MiB after a picture key |

`--opt 3` is 12.4 MB raw. From Create vault to the code: 45 to 48 ms at `z`, 34 to 37 at 3; from the scan to both devices ready: 299 to 306 against 281 to 285 (5 runs each). Nobody feels that, so `z` it is. The stand-stills below are about 15 % shorter at 3.

**Where it stands still** (one thread):
- about 0.95 s on each device after the first login, about 0.5 s after an unlock. I take it for the build of the store that Get uses, by when it comes; not profiled.
- **about 43 s for a key hidden in a picture** (32 at `--opt 3`). The page says so before it begins, and the guide takes the QR code. A browser may offer to stop the page. Cure: the module in a worker; not done.

## Faults of the app seen here

Not changed here, and in main's source at the time of the build. **No picture of the Blood app on a Mac was found in this repository** (those under `reference/` are the Swift app's), so they are judged by the source and by the toolkit's frame records, which are made before anything is drawn and are the same for a Mac.

| | Why it is not the demo's drawing |
|---|---|
| 1. Locked home: neither the Get field's hint nor what is typed is seen | `way_in.blood:62`, `get_field`: no `h`, so the toolkit's 34 points, less 18 above and 18 below. The text's box in the record is 0 high and its clip empty. The Swift's text there is 20 high, its Get button 60 (`frames/home-locked.tsv`) |
| 2. The same page: Get, disabled, has no capsule | `look.button` makes it with `text_box`; the toolkit paints no ground for a text (`gpu/encode.blood`, `has_surface`) |
| 3. The list's round Add button has no plus | `list.blood:79`: the button is `overlay`, the sign is not. The Metal host draws all that is not overlay first, as the demo does |
| 4. An entry's page: "Shared" twice, over itself | `sharing.blood:81`, `share_switch`: a clear colour is set round the switch, but the toolkit's switch writes its name in its own colour |

Sent to the sessions whose files they are. Mended there, they go with the next build.

## Not checked

Safari, Firefox, a real phone, a real keyboard on glass, input methods, a screen reader (each device has its controls as real buttons beside the canvas, not tried with one), slow networks, languages but English, a 3-device vault, files and notes beyond opening their pages.

## Build it

```sh
. <env of Blood 0.0.23>; export BLOOD_SRC=<vultisig/blood at the PIN> BLOOD_STD_STORE=<its std>
web-demo/build.sh <a folder for the workspace>        # writes web-demo/page/demo.wasm
node web-demo/test.cjs [folder for pictures]
```

`web-demo/blood/web` and `web-demo/blood/page` are put into the build's copy of the app; `blood/ui_app` is not touched.

## For the site, on the owner's word

Copy `web-demo/page/` to the site as `demo/`, let the server send `.wasm` as `application/wasm` and with brotli, and beside the other button:

```html
<a class="btn" href="demo/">Try Demo App Now</a>
```

A link, so nothing of the demo loads with the landing page.
