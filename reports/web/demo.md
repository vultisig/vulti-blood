# The demo in the browser

2026-12-27, decision 49. A page with a laptop, a phone and a watch. The laptop and the phone each run the Blood app's own code (`blood/ui_app`), built to WebAssembly; the watch is a sketch. **A demo, not the product. No cryptographer has reviewed it, and nothing is claimed for constant time or for wiping in a browser:** a browser compiles wasm as it likes and may copy its memory.

Open `web-demo/page/` from any web server (not as a file). Pictures: `hand-code.png`, `hand-code-asked.png`, `guide-dark-step-5.png`, `guide-phone-step-8.png`.

**Built from** `e97f3a1` and the toolkit at `e63e3896`, not from today's main: there the app does not build since `b254c9b` (`Open.read` in `core/session.blood` lacks `std.tasks.Tasks`, which `vb_mac_unlocked_vault_reconcile` now needs). `blood check app` says so without the demo's files too.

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

`node web-demo/test.cjs`, Chromium 159, headless, on Linux: 51 checks, 0 bad, twice in a row. Three visits:

- **By mouse and keyboard** on the canvases: a vault on two devices, the phone dragged over the code, an emergency code made, saved and checked, two logins typed, there on the phone, search, lock, Get, the 2FA code joined from both halves (the same as RFC 6238 by the browser's own HMAC), the laptop unlocked by the phone, Restart demo.
- **By "Show me"**, all nine steps, wide and dark; and on a phone's screen (390 by 844, touch).
- In each: 6 requests while loading, all to its own folder, **none afterwards**; nothing in the browser's storage; no error. The page's content policy forbids other addresses as well.

By hand once: Card, ID, Wi-Fi, import, Settings, Password health, Inbox and Files open without an error, and the picture key was made, saved and checked. xchacha and p256 alone, in node and Chromium: 74 checks each, 0 wrong.

## Size and speed

`node web-demo/measure.cjs`, the same machine (4 cores, 2.3 GHz Xeon, no graphics card), server on it too.

| | |
|---|---|
| `demo.wasm` | 8,090,840 bytes; gzip 3,146,786; **brotli 2,188,485** |
| the other five files | 54,698 bytes, 20,525 with gzip |
| page start to first picture of all three | 135 to 154 ms, 5 visits (no network in it) |
| all three made and drawn anew | median 1.7 ms, 95 % 2.4, worst 5.8 |
| that at each refresh, 3 s | 60 frames a second |
| at rest | 0 frames; 2 % of one core, from looking for the other device 5 times a second |
| memory of the module | 69 MiB after five steps; 357 MiB after a picture key |

`--opt 2` is 11.8 MB raw and stands still about 15 % shorter: not taken.

**Where it stands still** (one thread):
- about 0.95 s on each device after the first login, about 0.5 s after an unlock. I take it for the build of the store that Get uses, by when it comes; not profiled.
- **about 43 s for a key hidden in a picture** (32 at `--opt 3`). The page says so before it begins, and the guide takes the QR code. A browser may offer to stop the page. Cure: the module in a worker; not done.

## Faults of the app seen here

In the app's files, not changed; not looked at on a Mac.
1. Locked home: the Get field is 34 points high with 18 of padding above and below, so neither its hint nor what is typed is seen (`way_in.blood:62`).
2. The same page: Get, while disabled, has no capsule.
3. The list's round Add button: its plus lies under it (`list.blood:79`: the button is `overlay`, the sign is not).
4. An entry's page: "Shared" is written twice, over itself.

The demo shows all four. Mended in the app, they go with the next build.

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
