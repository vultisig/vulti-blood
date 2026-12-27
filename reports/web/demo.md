# The demo in the browser

2026-12-27, decision 49. A page with a laptop, a phone and a watch, and a second phone if the visitor presses **Add a phone**. The laptop and each phone run the Blood app's own code (`blood/ui_app`), built to WebAssembly; the watch is a sketch. **A demo, not the product. No cryptographer has reviewed it, and nothing is claimed for constant time or for wiping in a browser:** a browser compiles wasm as it likes and may copy its memory.

Open `web-demo/page/` from any web server (not as a file). **Is it the latest?** The last line of the page says it: "Build <hash of the page's files>, app <commit>, <time> UTC". Every file is asked for by that hash (`?v=`), so a browser cannot mix in an old one; `stamp.py` writes it, and the test fails when a file was changed without it. `index.html` itself has no such name: if the line is old, reload.

Pictures: `start.png`, `hand-code.png`, `hand-code-asked.png`, `guide-dark-step-5.png`, `guide-phone-step-8.png`, `picture-hiding.png`, `three-second-code.png`, `three-login-on-all.png`, `small-phone-2.png`, `shelf.png`, `shelf-small.png`.

**Built from** main at `b8a684f3` (the app) and the toolkit at `4b4cde86`. No patch of the app is in it.

## Can the compiler do it

Yes, unchanged: Blood 0.0.23 as released has `wasm32-wasip1` and `wasm32-unknown-unknown`. One thread; no clock, random numbers or files of its own, which the page gives. clang 18 and wasm-ld of this machine were enough. Only the compiler was downloaded (checksum compared).

## What runs, and what is a stand-in

| | |
|---|---|
| The app: its state, screens, jobs, work, protocol, QR maker and reader | as it is, two or three copies in one module |
| The core's cryptography | as it is, not changed; random bytes from `crypto.getRandomValues` |
| `sin`, `cos`, `exp`, `pow` and the like, for the picture key | the browser's `Math`. Not compared with a Mac's: a picture made here was read here, not elsewhere |
| The app's own files | STAND-IN: in memory (`Memory`) |
| Saving and choosing | STAND-IN for the save panel, the file chooser, Photos, the backup folder: see "Saving" |
| Clipboard, share menu | STAND-IN (`Scrap`): what is copied, or a code that is shared, goes to the visitor's clipboard; see "The clipboard" |
| Device keys, Touch ID | STAND-IN: keys in the page's memory; the check always says yes and shows a small picture |
| The network | STAND-IN: `bus.blood`, written after `Road`'s contract; frames as the app seals them |
| Camera | STAND-IN: the other device's code is drawn as a PNG by the app and read out of its pixels by the app. The Scan page says "No camera found." Breach check, Quick Look, help from the web: not there |
| Jobs | one at a time on the module's only thread, but for the key hidden in a picture |
| Text | the visitor's system font. Where the app measures a text itself the toolkit guesses 7.8 points a letter, so some are cut too early ("amber.e…") |
| Symbols | drawn by hand for the demo: Apple's may not be used here |
| The watch | A SKETCH after the Swift watch app at `3f6bfc16`: help the phone unlock, Ready, Unlocked, Code sent. No key, no message, nothing waits for it. That app never shows a code, so the sketch does not |

**The module runs in a worker,** one for all devices: they share the bus and the memory, and three would take three times the memory. It draws on canvases that belong to it, so the page itself is never held up. A key is hidden in a picture by workers of their own (`hiding.js`, `helper.js`), as many as the machine has cores but one, at most six, two on a phone. Each has a small module, `hide.wasm`: the port's own files (`blood/picture_key`, not changed) built for speed. It gets the picture and that one key, not the vault's memory. The app goes on meanwhile and shows its own progress.

The port tries marks of rising strength, and each against eight damages, one after another. The tries do not need one another, so the helpers make them at once, and the weakest mark that passes all is taken. **One difference:** when a mark has passed all, a weaker one still at its first try is not waited for, as a failing try can search six times as long. If that one had passed after all, the mark would be a step stronger than the port's; the picture has passed every damage either way. Compared byte for byte with the port's own `hide` on four pictures (`SAME=1:1,0:2,9:1,4:2 node web-demo/test.cjs`): 0 bytes differ.

The faint grid behind the first page is the app's own (`lattice`, `way_in.blood`), as in the Swift app: no seams of the drawing.

The phone shows the **Mac** app's screens at 390 by 760 points, not the iPhone app. The page says so.

## Saving

The owner found "no ability to save keys or codes in the onboarding". **It was the stand-in, not the app:**
- **Save to Files** answered "saved", but the file only went into the module's memory. Nothing was downloaded, and after a good save the app says nothing, because on a Mac the save panel has shown it. So the button looked dead.
- **Choose image** opened no chooser: it silently took the last file that same device had saved. Nothing could be brought from elsewhere, nor opened on another device.
- **Upload a picture**: Photos answered "failed", Files took the last saved file or closed. **Choose backup, Back up automatically, Restore from backup** answered "cancelled".

Now:
- **Save** downloads the file, made in the page and asked of no server, and puts it on the shelf "Saved in this demo" under the devices.
- **Choose** opens a small panel under the device: the things on the shelf, "A file of yours…" from the visitor's own disk (read in the page, sent nowhere), Cancel.
- **From the shelf** a key goes back by "Give to laptop" or a drag, wherever the app takes a dropped picture.
- **Back up automatically** writes to the shelf after each change, without a download.

**Not offered by the app** at these steps, so not there: Print and Copy (its text says "Print it", but there is no button), words to write down (the passphrase is the person's own), dragging the key's picture out of the window (row 127).

## Dropping

The owner: "drag and drop didn't work (off and on)". **It was the page, and it went by the place, not by chance:** each place worked every time or never. `web-demo/drops.cjs` drops real files through the browser's own drag (Chromium's `Input.dispatchDragEvent`), drags from the shelf, and takes the phone in the hand.

| | Before | Now |
|---|---|---|
| A key's picture on the Scan page: laptop, Phone, Phone 2; with the panel open | 24 of 24 | 120 of 120 |
| A file on the open list: laptop, Phone | **0 of 12** | 60 of 60 |
| A file right after load; right after Add a phone | **0 of 20** | 20 of 20 |
| The phone dragged onto the laptop's code by its screen | **0 of 2** | 10 of 10 |
| ... by its frame, by its name | 4 of 4 | 20 of 20 |
| A file on a vault's locked home | not counted | 30 of 30 |
| On the phone's frame; 20 points beside it | not counted | 60 of 60 |
| Two files at once; a folder of two | not counted | 5 of 5; 3 of 3 |
| On the phone while a key is hidden on the laptop | not counted | 15 of 15 |
| A key from the shelf onto the locked phone | not counted | 30 of 30 |
| The other device took it instead | 0 of 10 | 0 of 10 |

- A file from outside now goes the app's own way for a drop, as on a Mac: into the vault, or it waits for the next unlock. Before, the page passed on pictures alone, and on a few screens alone.
- A phone could be taken only by its edge, 9 points wide; now by its screen too, while there is a code to hold it to.
- A drag from the shelf that was cut short could hand over the shelf's old thing at the next drop from outside. By reading the code; mended, not counted.
- **Not joined:** the watch takes nothing and says so. A picture dragged out of another web page may hold no file; the page says so. Files over 64 MiB. A drop between devices goes to the nearest within 48 points, and else nowhere.
- **As on a Mac, and maybe not what a visitor expects:** an emergency key dropped from outside on the LOCKED HOME is saved as a file, it does not open the vault; for that it goes on the Scan page. From the page's shelf it does open it. On "Choose a picture to hide it in" the page hands a dropped picture to the app's chooser: the app's own drop does not read it there.

Chromium on Linux alone; a drag from a Mac's Finder, Safari and Firefox not tried.

## Every way to a vault

Walked by mouse and keys (`web-demo/vaults.cjs`), from the first page to a first login.

| Way | Laptop | Phone |
|---|---|---|
| This device alone: a code with a passphrase, and a picture key; both saved, given back, checked | PASS | PASS, with a picture of the visitor's own by Photos |
| ... opened with the code, then with the picture | PASS | PASS |
| ... with a backup at the end of set-up | PASS, saved | PASS, automatic |
| A phone and an emergency key as a QR code | PASS | PASS |
| ... as a picture | PASS | PASS |
| ... the other device alone opens the vault with it | PASS, code by a drag, picture by its button | PASS, the same |
| Two devices, no key ("Saved on my other device") | PASS | PASS |
| Three devices | PASS | PASS |
| A new phone joins the vault that is there | PASS | PASS |
| A backup read back into the open vault | PASS | PASS |
| Restored on a new device from a backup and both keys | PASS | PASS |
| A key as a file other than a picture, or as words; a decoy at set-up; a restore from the backup alone | NOT OFFERED | NOT OFFERED |

The restore ended in "Error: device key" until the app's `eb226c6e`: the person's check was asked for and not kept. Found here, mended there.

A name that no vault has, typed at Unlock, shows a code as any other does and says nothing: so it is meant.

## The second phone

**Add a phone** starts one more copy of the app on the same bus, called "Phone 2". It stands at the top beside Restart demo, under the watch, and as a dashed outline in the row; on a small screen also as a tab. Two phones at most. Wide: all in a row, and below about 1300 points Phone 2 and the watch go under the others. Small: the tabs get "Phone 2". The guide has one step more, after its nine, "if you like".

- **Which phone holds up to a code:** the page offers the button to the device the app's screen asks for ("your other device", "the new device"). One that is open and must scan gets "Lock it and hold up to …", for the app reads a code only where it is locked.
- **Remove Phone 2** locks it, lets its jobs end and takes it away with its files and keys, as if it were lost. The app does not know that: the vault still counts three, the two others open it, and Settings then offers "Replaces a lost device", which works with a phone added anew.

What the app refuses, in its own words:
- A new phone that scans the first code of Add device, which is for the vault's other device: "No vault on this device". The laptop waits on, and the page does not offer that button.
- A vault holds three devices. With three, Add device only replaces one.

It refused nothing else of what was asked for.

## Checked

`node web-demo/test.cjs`, Chromium 159, headless, on Linux: 214 checks, 0 bad; with `KEYS=only` the four walks with picture keys, 72 more, 0 bad; with `LONG=only` 23 more, 0 bad. The visits, beside those of "Every way to a vault":

- **By mouse and keyboard** on the canvases: a vault on two devices, the phone dragged over the code, an emergency code made, saved and checked, two logins typed, there on the phone, search, lock, Get, the 2FA code joined from both halves (the same as RFC 6238 by the browser's own HMAC), the laptop unlocked by the phone, Restart demo.
- **Made on three devices at once** ("This computer and two phones"): the first phone by its button, the second dragged; each linked to both others; a login of the laptop on both phones, one of Phone 2 on the others; then laptop and Phone, laptop and Phone 2, Phone and Phone 2, and Phone 2 and laptop open it, the third staying locked each time. Remove; the two left open it; added again, it knows nothing of the vault.
- **A third device later**, through Settings, Add device, Phone 2 added with the keyboard: it gets the login that was there, a new one reaches both others, three pairs open the vault. Then Phone 2 is removed, and a new one takes the lost one's place with both logins.
- **By "Show me"**, the nine steps and the optional one, wide and dark; and on a phone's screen (390 by 844, touch).
- **By finger** (taps and a swipe sent to Chromium, no real phone): the vault made, the keyboard up for a field and not for a button, a page of the app moved.
- **By what a screen reader has alone:** the page's real buttons and the keyboard, from Add vault to a login that arrives on the phone. The place is never lost, a field says its name and text, a secret holds dots, a switch says its state, what happens is told, Escape and Tab lead out.
- **A key hidden in a picture**, and it is on the phone too. **Copy password:** on the clipboard for its minute, then gone.
- In each: 18 requests while loading (more or fewer with the number of cores), all to its own folder, **none afterwards**; nothing in the browser's storage; no error; the page's own words and buttons on no screen. The page's content policy forbids other addresses to the page itself; a worker is bound by the server's headers only, so a site should send the same policy as a header.

By hand once: Card, ID, Wi-Fi, import, Settings, Password health, Inbox and Files open without an error, and a picture key was saved and checked. xchacha and p256 alone, in node and Chromium: 74 checks each, 0 wrong.

## Size and speed

`node web-demo/measure.cjs`, the same machine (4 cores, 2.3 GHz Xeon, no graphics card), server on it too.

| | |
|---|---|
| `demo.wasm` | 8,333,165 bytes; gzip and brotli of the build before, 8,322,584 bytes: 3,233,617 and **2,243,212** |
| the seven files of the page | 85522 bytes, 30827 with gzip |
| page start to first picture of all three | 146 to 164 ms, 5 visits (no network in it) |
| all three made and drawn anew | median 1.8 ms, 95 % 2.4, worst 3.4 |
| **with the second phone**, one vault on three | median 2.5 ms, 95 % 4.6, worst 1905: I take the slow ones for the stand-still below, for it was measured 4 s after the third device came; not profiled |
| that at each refresh, 3 s | 60 frames a second; with the second phone 60 too |
| at rest | 0 frames; 2.3 % of one core, 3.0 with the second phone, from looking for the other device 5 times a second |
| memory of the module | 69 MiB after five steps; **84 MiB with the second phone** after all ten; 224 MiB after a picture key |

`--opt 3` is 12.4 MB raw. From Create vault to the code: 45 to 48 ms at `z`, 34 to 37 at 3; from the scan to both devices ready: 299 to 306 against 281 to 285 (5 runs each). Nobody feels that, so `z` it is. The stand-stills below are about 15 % shorter at 3.

**What takes long.** The page itself never waits: longest gap 14 ms, measured while a key was hidden.
- A key in a picture: 19, 23, 24 and 41 s for four pictures, by three helpers on this machine; on one thread the port takes 34, 50, 76 and 91. In the page 23 s against 43 for the build before, one after the other; with other walks beside it 32 s. The app draws its progress at 60 frames a second, but for about a second soon after the start, the stand-still below: 35, 4, 24, then 60 each second; beside another visit 48, 0, 0, 30, then 60. The build before has the same. The Mac needed 5 s (`screens-mac.md`). A machine with more cores should do better; not measured. Each helper takes up to 280 MiB while it works.
- The three devices, not the page, stand still for about 0.95 s each after the first login and about 0.5 s after an unlock: one thread. I take it for the store that Get uses, by when it comes; not profiled.

## The clipboard

The app asks that a secret be taken off again after 60 seconds, and the page does it (seen in Chromium). It leaves the clipboard alone when something else was copied in the page since, or when the visitor was away from the page meanwhile: the page may not look what is there, and it may be theirs. **So a visitor who copies and goes to another window keeps the made-up password on the clipboard.** Where a browser refuses to write without a press, as Safari and Firefox may, it stays too; not seen.

## Faults of the app seen here

None is open. The restore, above, and four of drawing are mended in main and in this build, by picture: the locked page's Get field and its Get button, the Add button's plus, "Shared" twice.

## Not checked

A real screen reader (the thirteen faults of `a11y.md` are mended, and looked at in Chromium's accessibility tree alone), input methods, slow networks, languages but English, files and notes beyond opening their pages; Settings' own "Export emergency key" and "Make a new code and key"; a CSV or codes brought in through the chooser.

## Needs a Mac

Safari, Firefox and a real phone. Nothing is installed but, if wanted, Playwright's own browsers.

1. `cd web-demo/page && python3 -m http.server 8088 --bind 127.0.0.1`, then http://127.0.0.1:8088/ in Safari and in Firefox. A phone needs https or `localhost`: random numbers and clipboard are there only then.
2. By eye, in each: three devices within a second or two; text sharp and whole, none over its button; "Show me" through all nine steps; the phone dragged by its edge onto the laptop's code; typing, Backspace, arrows, Command-A and paste in a field; the wheel in Settings; light and dark; a narrow window shows one device.
3. "Make key", "Picture", any picture: the app says "Hiding the key in your picture", the ring turns, "Restart demo" answers meanwhile. Note the time.
4. Copy password on an entry's page: does it say "Copied, for 60 seconds"? Paste elsewhere at once; again, stay on the page for a minute, then paste: is it gone?
5. In the developer tools' network list, "disable cache" on: 18 requests while loading (more or fewer with the number of cores), none later, Restart demo included.
6. With Playwright's browsers there: `BROWSER=webkit node web-demo/test.cjs /tmp/webkit` and `BROWSER=firefox node web-demo/test.cjs /tmp/firefox` (make the folders first). Written for them, **run in Chromium alone so far**: a failure may be the test's.
7. VoiceOver: can the laptop's vault be made by it alone?

If it says "This browser could not start the demo", send the console's line.

## Build it

```sh
. <env of Blood 0.0.23>; export BLOOD_SRC=<vultisig/blood at the PIN> BLOOD_STD_STORE=<its std>
web-demo/build.sh <a folder for the workspace>        # writes web-demo/page/demo.wasm
node web-demo/test.cjs [folder for pictures]           # LONG=only: the picture key and the clipboard, two minutes; KEYS=only: picture keys, about five; SAME=1:1: the helpers' picture against the port's
node web-demo/drops.cjs                                # 383 drops, two minutes
```

`web-demo/blood/web` and `web-demo/blood/page` are put into the build's copy of the app; `blood/ui_app` is not touched.

## A public link

NOT published yet. `web-demo/publish.sh` puts `web-demo/page` of main on the branch `gh-pages`, a commit more each time, never replaced; without `--push` it only shows what would change. Tried against a repository on this machine, and the page then opened from a folder of a plain web server, as Pages has it: three steps of the guide, no error.

- Nothing in it needs `SharedArrayBuffer` or a header of its own. The content policy stands in the page and does not bind the workers; Pages cannot send it as a header.
- Pages picks the compression itself; `.br` files of ours it would not serve as such. So a visitor loads between 2.4 MB (brotli) and 8.9 MB (none). Not measured: this machine may not reach `vultisig.github.io`.
- Read again before publishing: the text files, and the texts in both modules, for paths, names, addresses and keys. Nothing but the licence's names, `vulti.org` and format words such as "BEGIN OPENSSH PRIVATE KEY", with no key after it.

## For the site, on the owner's word

Copy `web-demo/page/` to the site as `demo/`, let the server send `.wasm` as `application/wasm` and with brotli, and beside the other button:

```html
<a class="btn" href="demo/">Try Demo App Now</a>
```

A link, so nothing of the demo loads with the landing page.
