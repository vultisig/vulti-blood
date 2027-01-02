# The app built for wasm, in a page

2026-12-30, decisions 49 and 58. A page with a laptop, a phone and a watch, and a second phone if the visitor presses **Add a phone**. The laptop and each phone run the Blood app's own code (`blood/ui_app`), built to WebAssembly; the watch is a sketch. **A demo, not the product. No cryptographer has reviewed it, and nothing is claimed for constant time or for wiping in a browser:** a browser compiles wasm as it likes and may copy its memory.

Open `web-demo/page/` from any web server (not as a file). **Is it the latest?** The last line of the page says it: "Build <hash of the page's files>, app <commit>, <time> UTC". Every file is asked for by that hash (`?v=`), so a browser cannot mix in an old one; `stamp.py` writes it, and the test fails when a file was changed without it. `index.html` itself has no such name: if the line is old, reload.

Pictures: `start.png`, `hand-code.png`, `hand-code-asked.png`, `guide-dark-step-5.png`, `guide-phone-step-8.png`, `picture-hiding.png`, `three-second-code.png`, `three-login-on-all.png`, `files-carry.png`, `agent-filled.png`, `autofill-passkey.png`, `ssh-two.png`, `small-phone-2.png`, `shelf.png`, `shelf-small.png`, `two-vaults.png`. `picture-hiding`, `small-phone-2`, `shelf` and `shelf-small` are of December 27 and show the app's older look.

**Built from** main at `ad9ec761` (the app) and the toolkit at `e83a66ea`, by Blood 0.0.23. No patch of the app is in it. **All 221 features of the released Mac app are in the table at the end:** what works, what is a named stand-in, what a page cannot do.

## The app's own page (decision 79)

`web-demo/page/app.html`: the real app (`blood/ui_app` over the Blood core) fills the page as one device. A phone, and a second one, are put beside it only when somebody asks for them. The warning "An experiment, for test vaults only: do not put real passwords here" stands at the top all the time.

**What is kept.** After each write the device's files and the bytes its keys are made of go into the browser's IndexedDB (`vd_keep`, `kept.blood`; `keep.js`), sealed with AES-GCM under a key the browser makes and gives to no script (`extractable: false`). **The browser stores that key unsealed beside it:** in Chromium its bytes can be read in the profile's files (seen by the secure session), so a copied profile gives the key, and with it these files and the device's keys. The vaults' files are sealed by the app inside that. When the page is loaded again the vault is there, locked, and opens with its key as before. What does not decrypt is not written over: the page says so. One tab at a time (`navigator.locks`). "Delete everything" empties it.
**What that is not:** a Mac keeps the device's keys in its Secure Enclave; here whoever can use the browser, or copy its profile, has them, and a script of the same address could use them. No cryptographer has looked at this either. Clearing the browser's data deletes the vault.

| What a browser cannot do | Here |
|---|---|
| Pair with real devices, Bluetooth, the network, sync | absent. The phones on the page are the same app and talk inside the page alone |
| Touch ID, Secure Enclave | STAND-IN: the check always says yes; keys as above |
| AutoFill, the browser extension, ssh agent, AI agents, menu bar, Quick Look | absent; Settings shows some of them and they have nothing to work with. The page with all the stand-ins (`index.html`) still has them |
| Camera | a code is read from a picture, or off the other device on the page |
| Breached passwords | STAND-IN: a list of 20. Text in photos: only the page's own examples |
| Saving a file | the browser's download. Where the page lies inside another (an artifact) that one asks first, and takes known kinds of files only: the backup goes there in a ZIP (`zip.js`), and is taken back as it is or in the ZIP |

**What is published:** `python3 web-demo/out.py <folder>`: `app.html` as `index.html`, without its own content policy (the host sends one and adds a script of its own), and the languages as JSON. Everything else is `page/`'s, byte for byte.

**Checked, on the published files** (`PAGE=<folder> APP=1 node web-demo/test.cjs`, Chromium 159, headless, Linux; app `ad9ec761`, module 9,216,130 bytes, SHA-256 `ad823770d89c7b154b86e0d912f2805ef5d1af9f5b4075fe058955d6b1668203`, the first one; the one there now: see Blood 0.0.27): **515 checks in 33 walks, and 21 in the walk with one device (`KEYS=only`), 0 bad**, after mends of the walks alone.
- `stays`: login, 2FA code, card, note and file made on two devices, the page loaded again, all there after an unlock; two vaults, loaded again; what lies in the browser is sealed, no word of it to be read; everything deleted; a second tab refused; resized while it starts.
- `kept`: one device and its two keys, no phone at all: the picture saved twice, loaded again before the first backup, which is then asked for again; opened by the picture as a file, a backup, everything deleted, had back from the backup (in its ZIP) and the picture alone, loaded again. (On `ad9ec761` it walked the code and the picture, as the app then had them.)
- In the host's own viewer, run on this machine: starts, a vault with a login, a backup offered for download, loaded again, unlocked; no error. That viewer found a real fault that nothing else had: a frame resized while the page starts stopped the app. Mended.
- Not tried: the page as the owner sees it on claude.ai, a person's hand, Safari, Firefox and phones with this page. 13 walks do not apply, since they press what this page does not have (AutoFill, extension, agents, ssh, the system's buttons, watch, guide).

**For a host of our own** (`python3 web-demo/out.py --host <folder>`; decision 79: none is chosen). The same page and module, with a manifest, icons and a service worker (`web-demo/host/`): it installs as an app and opens without a network. The worker holds exactly the page's own files and asks for nothing else; it takes a build whole or not at all, and a newer one only when no page of the old one is open. An artifact's host refuses service workers, so there it does not install.
`node web-demo/host.cjs <folder> <folder of a newer build>`: Chromium 159: 14 checks, Firefox 162.0.2: 13, 0 bad: opened once, the tab closed, the server stopped, opened again, the vault unlocked with its login, another language, a newer build taken with the vault as it was, no request but to its own host. Chromium names nothing that keeps it from installing; **nobody has installed it**. Not tried: Safari, a phone, https.
The release archive (`sh release/build.sh wasm OUT`) is this build. On the unpacked archive, app `ebddf5951`, Blood 0.0.23, module 9,241,109 bytes: the same two runs, `stays` (30) and `kept` (21): 0 bad; not the other walks. Built twice with empty caches: the same bytes.

**Linking with devices elsewhere** ("Link devices (on trial)"), by iroh's relays alone: off at first, and only in the build for a host of our own. On claude.ai the setting is there, greyed, with the reason: that host lets a page reach no other. The artifact has it, greyed.
- Off is `index.html`, whose policy names no other host; on is `link.html`, whose policy names four relays. **A page's policy in its own text does not bind its worker,** and the worker is what would call: so the service worker gives `worker.js` the policy as a header. **On the very first visit, before the service worker is at work, only our own code keeps it from calling, no policy of the browser.**
- `host.cjs`, on app `56cac62ea`, module 10,109,440 bytes, SHA-256 `20574f6d2243bc0bbf2e63a185fdcee86985ffa1ae1a25e9db075aae58a4a7d2`: off, no relay is asked, not even when the page is told to; on, the four and no other, a host that the page does not name is not reached; off again, nobody is asked. Every ask ends at a proxy of the test, which refuses it. A build without the header fails two of these checks. Chromium: 22 checks, 0 bad, twice; Firefox 162.0.2: 21, 0 bad, 8 runs of 8.
- The first versions of this test went through this machine's own proxy and logged in to a public relay three or four times, with keys made for the moment and nothing of a vault. They should not have.
- Playwright's Firefox freezes the page's worker (3 of 47 loads: the page has its tab lock, the worker is silent); the test then loads the page again in the same tab, and fails for anything else. A Firefox that nothing drives started 89 times of 89, the setting turned on and off and the page loaded again in turn, with no vault in it.
- **Pairing through this setting and the service worker** (the iroh session's run, Chromium, relays of this machine, `reports/net/iroh/browser.md`): our Linux app 47 checks with its vault and 51 with the page's, the released engine 34, 0 bad. It also found that linking turned on and off at once ended on; mended (`link.mjs`, red before). **Not run: a public relay, Firefox or Safari with a relay that answers, a phone.**
- A host that gives out `index.html` without our service worker has to send the same `connect-src` as a header with `worker.js`.

**Both pages on that module**, Chromium 159: `index.html` 736 checks in 45 walks, 71 with keys, 23 long, `drops.cjs` 383 of 383; the app's page (the artifact's form of it) 515 in 33 walks and 21 with one device; 0 bad.

**The release archive with main of the afternoon merged in** (`release/build.sh wasm`, commit `2756ffc55`, Blood 0.0.23, a rehearsal: 4,628,109 bytes, SHA-256 `7723fa1a66f89c073d0671e04de099eacf194aa78c46384a770d5d066c8caeb7`; module 10,140,576 bytes, `f2eff020712c9896021da26ae7e0255c6a90524bc2975016576d549eab73448d`): `host.cjs` 22 in Chromium and 21 in Firefox, the app's page 515 in 33 walks and 21 with one device, 0 bad. Built once. The module in `web-demo/page` is the one before that merge; `index.html` was not walked on the newer one.
A release build takes the runtime's switches out of the environment by a C file (`in_release/no_switches.c`). wasm goes without it: no C library, and none of the module's 23 imports gives an environment. `web-demo/build.sh` fails if the module names a switch or asks for one.

**A vault on one device has a picture as its only key** (decisions 81, 83; merged from the branch that brings it, app `fd72073f1`). Nothing of the page's own had to change but one line of its text. Walked on the laptop and on the phone: Next is off until two copies are saved; the second is read back; the first backup is not passed by, and is asked for again after a Lock; restored on the other device from the backup and the picture alone. A browser does not say where a download went, so the app counts two saves, not two places. `web-demo/older.cjs <build before> <this build>`: a vault made with a code by an older build opens here by its picture and by its code, with its login.

**The committed module now:** 10,180,137 bytes, SHA-256 `7710dbc16a5d12166f7d6103c9773ba55ef0e47e5a783c25124416294567e360`, Blood 0.0.23, with the picture as the only key and the iroh that sleeps. `index.html` 736 checks in 45 walks, 80 with keys, 23 long, `drops.cjs` 383 of 383; the app's page 515 in 33 walks and 23 with one device; `host.cjs` 22 in Chromium, 21 in Firefox: 0 bad.
- Hiding the key in a picture takes 31 s here, 66 to 82 s with four pages at it at once; one walk passed the test's limit of 118 s with more running beside it. The limit is 240 s now.
- With linking on the page's iroh woke for nothing (found by the fuzzer, mended by the iroh session). Timers a second in the worker, before and after: no relay answers, 213 and 0.9; a code on the screen, 26 and 0.7. Not measured: a code while automatic sync is on.

**A fault of the page, found by these runs and mended:** with a newer build waiting, a page that was loaded again no longer said so (`install.js` told only of one that came while it looked). It was taken all the same once every tab was closed. The new check was red before, in Chromium. **Seen once and not explained:** in one Firefox run of 21 with a newer build, the old build's store was still there right after the new one had opened. It did not come again; the check now waits up to 10 s for it and names what it finds.

It is an artifact on claude.ai, private to its owner, who alone can share it. Not on GitHub Pages.

## What changed on December 30

- **Vaults can be made and saved again.** From `cd545c3b` to `61852d39` they could not: the stand-in for the disk had no `checked_read` and `checked_remove`. All ways to a vault are walked again below.
- **Nothing of the page before stays under the next.** The app moves from page to page, and its first page moves as one arrives, by a message for each frame. The demo's loop never sent it, so the logo and "VULTI" stayed over what Get found. Mended (`Dev.step`); the test in `hand` is red without it.
- **The app's own measuring of texts is answered by the canvas.** The toolkit's test loop, which the demo used, guesses 0.6 of the font's size for each letter. `blood/ui/demo_measure.blood`, a file more in the demo's copy of the toolkit, does what a real window does. So names are no longer cut too early, and buttons are as wide as their words. The test in `hand` is red without it ("Edit": 33 points for 25).
- **The new onboarding and Settings are followed.** The setup comes before the vault's name, and Settings has pages of its own ("Devices and activity"): the guide's last step and the walks go that way. Eleven new signs are drawn, the marks of the cards' networks among them. An empty vault is not asked for a backup any more; the walk makes it in Settings.
- **A second vault on one device,** as the app offers it on its locked page: another home in the page's memory, by the rules of the app's `Mount` (`Homes`, `account.blood`). Walked on laptop and phone: begun and left, made, switched there and back; neither shows the other's logins.
- **A fault of the page, mended:** the popup of the browser extension emptied a form that was opened while the one before was still being saved. The test in `extension` is red without the mend; it was why that walk failed now and then.
- Written by another session since December 27 and read again here, no fault found: the watch's signs, layout and keyboard, the row menu's keys, triangles, the canvas's size before the first picture, reopening after Quit.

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
| Camera | STAND-IN: another device's code is drawn as a PNG by the app and read out of its pixels by the app; on a form the page holds up a made-up code. Or, if the visitor presses for it and allows it, the computer's own camera, whose picture stays in the page: **never tried with a camera** |
| What the system tells the app: sleep, screen lock, another account, idle, window closed, quit | STAND-IN: buttons in "What a computer does around the app" |
| A row's menu, a date's field, Quick Look, help's window | STAND-IN: the page draws them; what is in them the app says |
| Pictures other than a plain PNG; JPEG and PNG written | the browser does it, where the Mac's shell has macOS do it |
| Text in a picture | STAND-IN: only the page's two example pictures have their text (`samples.js`). No browser reads text in a picture |
| Breach check | STAND-IN: 20 well-known bad passwords in the page (`jobs.js`), in the form of the real service's answer |
| Browser extension, AutoFill, AI agent, a bot, ssh and git, their websites and servers | STAND-IN: small programs of the page (`programs.js`). They speak to the app by its own door (`app.doors`), in the real helpers' messages; what answers is the app. AutoFill's panel is the app's own (`app.fill`) |
| A second account on the Mac | STAND-IN: one more copy of the app, with a shared folder in memory (`account.blood`) |
| A bot | STAND-IN: Phone 2 is marked as a bot, and its ask is laid where a session's message comes in: that message does not cross the bus |
| Jobs | one at a time on the module's only thread, but for the key hidden in a picture |
| Languages, help | the released app's own, from `vultisig/vulti` at the pin (26.9, `fd40ba83`; `web-demo/words.sh`): `site/help.json` unchanged, and `i18n/words/*.json` with our own (`blood/i18n/own`) packed by `blood/i18n/pack.py`, which the app reads itself. Until 27.8 the pack was that of December 30: some 250 texts of each language stood in English. Dates, sizes and numbers by the browser's `Intl`. Help's pictures are not there |
| Text | the visitor's system font, measured on the canvas |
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

**Not offered by the app** at these steps, so not there: Print and Copy (its text says "Print it", but there is no button), words to write down (the passphrase is the person's own).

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

Chromium on Linux alone; a drag from a Mac's Finder, and dragging in Safari and Firefox, not tried.

## Every way to a vault

Walked by mouse and keys (`web-demo/vaults.cjs`), from the first page to a first login.

| Way | Laptop | Phone |
|---|---|---|
| This device alone: a picture as the only key, saved twice, one copy given back and checked | PASS | PASS, with a picture of the visitor's own by Photos |
| ... opened with the picture | PASS | PASS |
| ... with a backup at the end of set-up, which is not passed by | PASS, asked for again after a Lock | PASS |
| A phone and an emergency key as a QR code | PASS | PASS |
| ... as a picture | PASS | PASS |
| ... the other device alone opens the vault with it | PASS, code by a drag, picture by its button | PASS, the same |
| Two devices, no key ("Saved on my other device") | PASS | PASS |
| Three devices | PASS | PASS |
| A new phone joins the vault that is there | PASS | PASS |
| A backup read back into the open vault | PASS | PASS |
| Restored on a new device from a backup and the picture alone | PASS | PASS |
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

`web-demo/test.cjs`, Chromium 159, headless, on Linux, the committed module: the page with all devices (`index.html`), app `ad9ec761`: **736 checks in 45 walks, 0 bad** (each by `ONLY=<name>`, two at a time; `help` checked a moment too early once, mended and run again); `KEYS=only` 71 more, `LONG=only` 23, `drops.cjs` 383 of 383, `signs.cjs`, `triangles.cjs`, `menu.cjs`, `fit.cjs`: 0 bad. After that the page's script got one line more (a frame folded away), and `stays`, `logins`, `help`, `hand`, `fit` ran again.

**In Mozilla's own Firefox 162.0.2** (`archive.mozilla.org`, linux-x86_64, SHA-256 `3d49013a713e8b3d17782bfc691fc1990f8a29b95c6548b6916b9c7a15106a31`, as in its `SHA256SUMS`), headless, the module of app `7d3c5bb1`, before the app's own page was made: **708 checks in 44 walks, 0 bad** (`BROWSER=firefox CHANNEL=moz-firefox BROWSER_PATH=<firefox>`); 8 of the walks only after the tests were mended for Playwright's driver, none after a change of the page. What that driver cannot do there: drop what it drags (on any page), press the Menu key, take pictures under the page's policy; so a drag from the shelf, `finger`, `guide-phone`, the picture keys and `drops.cjs` are **not tried in Firefox**. It also freezes the page's worker now and then as it attaches; a Firefox that nothing drives was ready 200 times of 200 (`plain.cjs`).

The features one after another are `web-demo/around.cjs`; which walk shows what is in the table at the end. The visits, beside those of "Every way to a vault":

- **By mouse and keyboard** on the canvases: a vault on two devices, the phone dragged over the code, an emergency code made, saved and checked, two logins typed, there on the phone, search, lock, Get, the 2FA code joined from both halves (the same as RFC 6238 by the browser's own HMAC), the laptop unlocked by the phone, Restart demo.
- **Made on three devices at once** ("This computer and two phones"): the first phone by its button, the second dragged; each linked to both others; a login of the laptop on both phones, one of Phone 2 on the others; then laptop and Phone, laptop and Phone 2, Phone and Phone 2, and Phone 2 and laptop open it, the third staying locked each time. Remove; the two left open it; added again, it knows nothing of the vault.
- **A third device later**, through Settings, Devices and activity, Add device, Phone 2 added with the keyboard: it gets the login that was there, a new one reaches both others, three pairs open the vault. Then Phone 2 is removed, and a new one takes the lost one's place with both logins.
- **By "Show me"**, the nine steps and the optional one, wide and dark; and on a phone's screen (390 by 844, touch).
- **By finger** (taps and a swipe sent to Chromium, no real phone): the vault made, the keyboard up for a field and not for a button, a page of the app moved.
- **By what a screen reader has alone:** the page's real buttons and the keyboard, from Add vault to a login that arrives on the phone. The place is never lost, a field says its name and text, a secret holds dots, a switch says its state, what happens is told, Escape and Tab lead out.
- **A key hidden in a picture**, and it is on the phone too. **Copy password:** on the clipboard for its minute, then gone.
- In each: 24 requests while loading, more or fewer with the number of cores, all to its own folder, **none afterwards, until linking is turned on**; nothing in the browser's storage; no error; the page's own words and buttons on no screen. The page's content policy forbids other addresses to the page itself; a worker is bound by the server's headers only, so a site should send the same policy as a header.

xchacha and p256 alone, in node and Chromium: 74 checks each, 0 wrong.

## Size and speed

`node web-demo/measure.cjs`, the same machine (4 cores, 2.3 GHz Xeon, no graphics card), server on it too.

| | |
|---|---|
| `demo.wasm` | **10,180,137 bytes; 10,109,440 when linking came; 9,216,130 without (the two before it: 9,181,105, or 2,552,182 with brotli)** (8,803,086 on December 27) |
| `hide.wasm` | 466,084; 172,260; 134,959 |
| the eleven languages, one pack | 219,898, packed already; 33 texts more that the released app lacks |
| the whole page | 10,153,905 bytes; 4.15 MB with gzip, about 2.98 MB with brotli |
| page start to first picture of all three | 260 to 310 ms, 5 visits (no network in it); 153 to 177 on December 27, not looked into |
| all three made and drawn anew | median 4.7 ms, 95 % 5.6, worst 6.9 (2.1, 2.7, 3.4 on December 27) |
| **with the second phone**, one vault on three | median 4.7 ms, 95 % 7.9, worst 790: I take the slow ones for the stand-still below; not profiled |
| that at each refresh, 3 s | 51 frames a second; with the second phone 55 (59 and 57 an hour before; the machine is shared) |
| the first page at rest | 0 frames, 0 %: its planets turn for 2.4 seconds and then stand; with "reduce motion" they do not turn |
| at rest, a vault open | 0 frames; 4.5 % of one core, 6.3 with the second phone, from looking for the other device 5 times a second |
| memory of the module | 72 MiB after five steps; **88 MiB with the second phone** after all ten; 241 MiB after a picture key |

`--opt 3` is 12.4 MB raw. From Create vault to the code: 45 to 48 ms at `z`, 34 to 37 at 3; from the scan to both devices ready: 299 to 306 against 281 to 285 (5 runs each). Nobody feels that, so `z` it is. The stand-stills below are about 15 % shorter at 3.

**What takes long.** The page itself never waits: longest gap 14 ms, measured while a key was hidden.
- A key in a picture: 19, 23, 24 and 41 s for four pictures, by three helpers on this machine; on one thread the port takes 34, 50, 76 and 91. In the page 21 to 23 s against 43 before the helpers, one after the other; with other walks beside it 32 s. The app draws its progress at 60 frames a second, but for about a second soon after the start, the stand-still below: 35, 4, 24, then 60 each second (on December 30 it stood for 3 to 5 seconds, with the build before as well: the machine was slower); beside another visit 48, 0, 0, 30, then 60. The build before has the same. The Mac needed 5 s (`screens-mac.md`). A machine with more cores should do better; not measured. Each helper takes up to 280 MiB while it works.
- The three devices, not the page, stand still for about 0.95 s each after the first login and about 0.5 s after an unlock: one thread. I take it for the store that Get uses, by when it comes; not profiled.
  **December 31, profiled** (Chromium's profiler in the page's worker, modules built with `--symbols`, three runs each): the one some 4.5 s after the code of a new vault was read is not Get's store. It is the job that reads the device's activity box (`app.lockbox.left`), once for each device: `ensure` seals the first filler box (`mac.activity.filler_box`, 1.6 to 2.2 s for two devices), `read` opens it again (`vb_mac_unlocked_vault_open_activity_box`, 1.6 to 1.9 s). Three quarters of the job are `key_shares.p384.times`, the multiplication on P-384; `__multi3`, 64 by 64 bits, which wasm has no instruction for, is a quarter of it by itself. For both devices together 3.5, 3.5 and 4.1 s on Blood 0.0.27 (app of 4430), 3.2, 3.2 and 4.3 on 0.0.23 (app `fd72073f1`): the same within the noise. The 0.95 s above was another moment, after a first login, and was not measured again. The other platforms do the job beside the window.

## The bar's rows (`reports/production/ledger.md`), on 4440 and newer

"Experiment": it stays so, and the page says "An experiment, for test vaults only: do not put real passwords here" all the time.

| Row | What was found | State |
|---|---|---|
| F features | 221 rows below: works, stand-in, not possible, each named. No linking with real devices | experiment |
| U moves | By the upgrade session, on this page with 4440's module: a backup, code and picture of the released 26.6, 26.7, 26.8 and 26.9 open here, 8 runs of 8, 69 entries of 69, 24 logins of 24 with their four values; one note's NUL is U+FFFD in the CSV, as `csv.blood` says it does. Cards, notes and files counted, not compared. **The other way is refused, as decided (81):** 0 of 4 versions take a browser's vault from its files; it would move by Add device, which the page does not have | in: ran. Out: refused as decided |
| I in place | Does not apply: no released app runs in a browser, so there is none to replace. A vault of an older build of this page opens (`older.cjs`) | does not apply |
| S secrets | Nothing of a pasted or typed password is left in the module's memory (`paste.cjs`). The key that seals the kept files lies unsealed in the browser's profile, and a copied password can stay on the clipboard: a browser gives a page nothing better without a new key design | experiment |
| T stand-ins | The fingerprint check always says yes, and the page says so | experiment |
| C, V core | By the core session, on the pin (565f42c7b), commit `61e005591`: the core for wasm32 against the Rust, `checks/watch/wasm/run.sh`, 24 parts, two seeds, 3,560,884 cases, 0 traps, 2 wrong, both `hidden_picture_hide`: Node's cosine and powers round otherwise than glibc's; with glibc's in their place 0 wrong. Broken copies caught: 9 of 9. So a key hidden in a picture here can give other bytes than a native app's. A native app opens such a picture: "Key pictures of a browser" | ran |
| P speed | "Size and speed", and "With 1,000 logins": import and unlock in pieces, the longest turn 100 and 67 ms; half a second at a time remains in the core's own calls. No released app in a browser to compare with | measured |
| L look | 10 screens, light and dark, beside the Swift app's pictures (`reports/handoff/mac/ui/reference`), by eye, one person's: the same parts in the same places. Not the same: red for gold, the planets, settings in groups, setups as a list, "software key" at the foot, no window buttons: the shared app's own, on every platform. No pixel was compared | by eye |
| M testing | `net.cjs`, `storm.cjs`: next section | ran |
| R store | `release/check.py web` on the archive: 30 files, 0 found, 0 faults, twice; NOTICE and THIRD-PARTY-NOTICES are in it. What a reader is given: walk `reader`, 30 good, 0 bad, by Chromium's accessibility tree. **No real screen reader was run** | archive ran; reader needs a person |
| D docs | "Build it" is new and was followed on a fresh clone with an empty home, commit `c5e000a7f`: the compiler, its std store and the toolkit built there are the pinned bytes, and the archive came out; 8 minutes in all | ran |
| E release | Twice from nothing, on 4440, `demo.wasm` and `hide.wasm` the same bytes; the archives were not (3 bytes): git shortens a commit's name by the size of the clone, and the page says that name. Mended in `build.sh`: at `c5e000a7f` a fresh clone and the old one gave one archive, byte for byte, `cc204c54f3d387841a5c1401a792849387bcc6a2384ad81b8c58fe99bab09c60` | ran |

## A full disk, a killed browser, a bad network

`net.cjs` (28 checks), `storm.cjs`; Chromium 159, Linux.

- **Killed (SIGKILL) while it saves:** 66 times at a random moment within 260 ms of Save, or right after it was kept. No login that the page called kept was lost; 33 of those in flight were there, too; the vault opened each time.
- **No more room for this page (quota):** the page says NOT kept, the app goes on, and with room again all is kept. Nothing lost.
- **A disk with not one byte left: Chromium deletes the page's whole store.** Seen in 7 of 9 profiles at the second such moment, in none of the nine at the first; the folder was empty before any code of ours ran again. The page up to 4440 then began with "Add vault" and said nothing. **4438, on the public page, has this fault.** Mended: what the browser did not take is written again every three seconds, all of it if the store is gone, and "Kept" is said only when nothing is owed; the page asks before it is closed meanwhile, and has a button, Save a backup; and if a vault is gone at the next visit it says so. For that one word is kept (`localStorage`, "1"), which says that there was a vault and no more. Four full disks in a row: nothing lost. **Not to be mended here:** the page closed all the same while the disk is full.
- **The browser was never asked to keep the store for good:** the call was in a worker, where there is none. The page asks now, once there is a vault. Whether a browser grants it is its own affair.
- **The network:** the module cut off half way, a script or the module refused (503): the page says that it did not arrive whole, and starts when loaded again. Languages, help or the picture's helpers refused: the app starts. Twenty seconds for the module: it says that it loads, and starts.
- Not tried: a tab killed by the system alone, Firefox and Safari in all of this, a phone short of memory.

## The clipboard

The app asks that a secret be taken off again after 60 seconds, and the page does it (seen in Chromium). It leaves the clipboard alone when something else was copied in the page since, or when the visitor was away from the page meanwhile: the page may not look what is there, and it may be theirs. **So a visitor who copies and goes to another window keeps the made-up password on the clipboard.** Where a browser refuses to write without a press, as Safari and Firefox may, it stays too; not seen.

## Faults of the app seen here

Seen, not decided: "Password health" comes in a moment after the first login and moves the list down 40 points, so a quick press can miss its row.

Mended by the app's owner on December 30: **Done** stood left of the middle where a phone gives a code; a password revealed on Get's card had the M over the next letter; a notice on the locked home pushed Unlock out of sight in a small window.

Found here and mended by the app's owner in `9585768a`: with the vault open, the + menu had no "Secret key", so no key for ssh could be made (rows 95, 177 to 179).

On the "shared" page the row of a member had no text for a screen reader; on the page of 4438 it says "Ben, Account here · Nothing received yet · Never connected".

The restore, above, and four of drawing are mended.

**A fault of the demo, mended:** when the app locks, it waits for its jobs, and the stand-in for threads gave it one in a turn. So it could stand still for ten seconds, or for good if something was being saved.

## Not checked

The rows marked "not walked" in the table. A real screen reader, input methods, slow networks, the computer's own camera, Safari, Edge, dragging in Firefox, a real phone. No person has used it here, only scripts.

## Needs a Mac

Safari and a real phone. Nothing is installed but, if wanted, Playwright's own browsers.

1. `cd web-demo/page && python3 -m http.server 8088 --bind 127.0.0.1`, then http://127.0.0.1:8088/ in Safari. A phone needs https or `localhost`: random numbers and clipboard are there only then.
2. By eye, in each: three devices within a second or two; text sharp and whole, none over its button; "Show me" through all nine steps; the phone dragged by its edge onto the laptop's code; typing, Backspace, arrows, Command-A and paste in a field; the wheel in Settings; light and dark; a narrow window shows one device.
3. "Make key", "Picture", any picture: the app says "Hiding the key in your picture", the ring turns, "Restart demo" answers meanwhile. Note the time.
4. Copy password on an entry's page: does it say "Copied, for 60 seconds"? Paste elsewhere at once; again, stay on the page for a minute, then paste: is it gone?
5. In the developer tools' network list, "disable cache" on: 24 requests while loading (more or fewer with the number of cores), none later, Restart demo included.
6. With Playwright's browsers there: `BROWSER=webkit node web-demo/test.cjs /tmp/webkit` and `BROWSER=firefox node web-demo/test.cjs /tmp/firefox` (make the folders first). Written for them, **run in Chromium alone so far**: a failure may be the test's.
7. VoiceOver: can the laptop's vault be made by it alone?

If it says "This browser could not start the demo", send the console's line.

## Blood 0.0.27

**December 30, on the pair that is proposed, not yet final, for every platform:** compiler `0dda65b32` of `vulti/targets-0.0.27`, built here by the recipe of `reports/fork/move-0.0.27/compiler.md`, SHA-256 `eb60a19bae93625bf17239b2fc25478b135462f7334b263f800d99337d6f538f`, as announced; toolkit `2579547b5`, and then `d8f45f359`, which differs in Android's files alone and gives the same archive, byte for byte (`UI_REV`; `workspace.sh` still names `63b83b6f`). No change of ours was needed.

**The later candidates give the same archive and modules, byte for byte,** so the counts below hold for them: compiler `565f42c7b`, built here by the same recipe, SHA-256 `f77f9ca7f8b27d60757b2b9268a34e229b819e658cc873dbdb2f5792b49b712b`, with toolkit `83bd1933d`.

**On toolkit `7877893dc`, the head that is proposed now, with compiler `565f42c7b`** (it changes the code of every platform, so the bytes above do not carry): commit `e30fd19da`, archive 4,518,170 bytes, SHA-256 `291b77ce1502c0d1e625364286581608fba8045cc031a900906a86e897a92c50`; `demo.wasm` 9,665,525 bytes, `24e16acc8a66fa711cd038973d2032f3ad2b51c4a90bdccc92cb3101c047eb16`. Built once. `index.html` 736 checks in 45 walks, 80 with keys, 23 long, `drops.cjs` 383 of 383; the app's page 515 in 33 walks and 23 with one device; `host.cjs` 22 in Chromium, 21 in Firefox; `older.cjs`, from a build of the afternoon: 0 bad. Two of the 80 failed at first: the test looked for Next at once after the second download, and it comes on a moment later; the test waits now, and the walks with it ran twice more. Pairing was not run on it.

**The artifact is this module since December 30, 22:26 UTC** (commit `ff3205e50`, by which the page's last line names compiler and toolkit and says that they are proposed, not final; built again, the same module; the archive with that line: 4,518,327 bytes, SHA-256 `06043e02d54940d5eedce4ae9b976ee5aeb656a6534496d0f6d53fe11b5757cf`). On its very files before the update: a vault on one device made by the build that was there (`c74a554e`, app `ad9ec761`, the same bytes by SHA-256) opens by its picture and by its code, with its login; `stays` 30, `kept` 23, `logins` 18, `three` 28, 0 bad; in the host's own viewer on this machine: a vault, a backup, loaded again, unlocked, no error. After it: all 22 files there have the SHA-256 of ours. Nobody has opened it on claude.ai yet, as far as is known here.

**The committed module since December 31** is by these two, from main `bd06abde7`: Build `aa3c1eed`, 9,669,081 bytes, SHA-256 `066a9149a4bd6b9864476ec247c3274138dfef1a87ba10984e2d2798fe731c12`. A login saved, both devices locked, then any 8 bytes of its password looked for in the module's memory, three times each: pasted 12 characters 0, pasted 24 characters 0, typed 12 characters 0. The module before it: 20 places and more after a paste of 12. The artifact's files, by the same check: 0.

**Build `2a83400c`** (app `daa60c3b9`, module SHA-256 `75ba7e757e22d3eff522f97722244a5a25b42444ffe99fb8f94b6956c36105c0`), with the mend of the copies that a pasted password left: right after a paste 0 of 30 leave one, about one in three before (`NOW=1 paste.cjs`). The "0" of the days before was of too few runs: after a Lock something was left in one of about 60. `index.html` 781 checks in 45 walks, 81 with keys, 24 long, `drops.cjs` 383 of 383; the app's page 548 in 33 walks and 24 with one device; `host.cjs` 22 in Chromium, 21 in Firefox; an older vault opens: 0 bad. A check more in each run than before: what is drawn.

**Release build 4430** (main `6e5d76349`; archive 4,609,372 bytes, SHA-256 `2461a3adb3d982db75f48384111c54a811f53bf0076d14cd736188fd0a95f066`; `demo.wasm` `a5a412d28d50819ab348d2f3328d00f47c5e469b6f85bdff60bf617872bcfe4e`), the page here byte for byte: `index.html` 781 checks in 45 walks, 81 with keys, 24 long, `drops.cjs` 383 of 383; the app's page 548 in 33 walks and 24 with one device; `host.cjs` 22 in Chromium, 21 in Firefox; vaults of an older build and of 4424 open; nothing is left of a pasted password: 0 bad. Two tests were mended on the way and those walks run again, with no change of the page: `more` follows the app's new AutoFill guide; the long one no longer counts the stand-still above as the picture's. The app's first-run page does not show here: a browser has no such settings to allow.

**Release build 4438** (main `7c86390a6`; archive 4,668,889 bytes, SHA-256 `4f9adf3d9de0fe130df570f505cef64f43d47aca7d44e29498668643005cd0c4`; `demo.wasm` 10,003,333 bytes, `b520f8b71b1aad6b42a509a846a24ca2fb32d3a4faa1497c4ee13689788e1ff3`), the page here byte for byte, on the public page and the artifact since December 31: `index.html` 781 checks in 45 walks, 81 with keys, 24 long, `drops.cjs` 383 of 383; the app's page 548 in 33 walks and 24 with one device; `host.cjs` 22 in Chromium, 21 in Firefox; vaults of an older build and of 4430 open; nothing is left of a pasted password; drawn text fits: 0 bad. An experiment, for test vaults only; not an approved release. The public address itself was not loaded from the test machine, which cannot reach it: the files of its branch were checked. 4435 passed the same suites and was not put on either page.

**With 1,000 logins** (4438, one run): the import stood still for up to 3.1 s, an unlock for 3.2 s, so there was no moment to press Cancel or Lock. **In pieces since** (`vulti-wip/wasm-parts`, not in a build yet; `web-demo/many.cjs`, Chromium, one run each): the longest turn of the import 100 ms (3,552 before), of an unlock 67 ms (1,605 before), 41 to 48 ms and less otherwise. In all the import takes 4.2 s (5.4 before, beside another run), the unlock 4.2 (3.3 before): the pieces cost about a quarter there. Cancel in the middle of an unlock leaves the vault locked, and it opens the next time; a Lock in the middle of an import saves all of it first; 1,200 of 1,200 after a reload. The app's fast tests, native: 1,009 of 1,009; a broken copy that loses what was sealed ahead is caught. An unlock opens nine logins at a time in a browser (`Open.open_on`); a save seals eight in each turn of the page (`app.ahead`), and is one job to the app as before. No cryptography was changed. On that module: the app's page 548 checks in 33 walks and 24 with one device, 0 bad; `index.html` 771 good and 1 bad in 45 walks (the next line); nothing left of a pasted password, NOW 0 of 18.
**A press on Save that did nothing, explained and mended on the page:** in the walk `reader` 7 of 105 runs on that module and 6 of 83 on the one before; the form stood there, filled in, and nothing was lost. The app puts a form's Save off while anything is saved, also by itself (`App.can_save`), and a press in that moment is nobody's: in all 7 runs that recorded it Save was on when it was pressed, off in the turn between the page's two calls, and on again after. The page now waits until it is on: 85 of 85. **By mouse or finger, and on every platform, the app itself still loses such a press** until `can_save` is changed there.
Nothing of an import's passwords is left after both devices are locked (`given.cjs`, 60 logins: 414 places open, 0 locked). Of the user names 261 places are, 268 before the pieces: they are no secret to the app and are not wiped.
**What still stands still, for up to half a second at a time:** one box of the activity, opened in one call of the core (about 490 ms each, four after an unlock, two of about 960 after a new vault), and Get's store after an import (100 to 370 ms, some twelve times). To cut these the core's own calls would have to be cut, which would want its proof anew. The page itself never waits for any of it.

**Release build 4440** (main `3bbb86e26`; archive 4,662,672 bytes, SHA-256 `45f08e71df00cfcd35c76fd040e449bd63c66903a77527ea2929f8d979ad0c1d`; `demo.wasm` 9,990,403 bytes, `c6cb856a44c38c8d1632cd7ae633ca61b1c8caa5016480ac2ecb77222ba0bb69`): `index.html` 760 checks good and 12 bad in 45 walks: 11 in `hand`, `guide-dark` and `guide-phone`, which pressed the "Show code" that 4440 has at the list's foot in place of the one on the card (mended in the page and the test, 72 good, 0 bad after it), and one in `later`, good when run again: a slow moment, I take it. 81 with keys, 24 long, `drops.cjs` 383 of 383; the app's page 548 in 33 walks and 24 with one device; `host.cjs` 22 in Chromium, 21 in Firefox; an older vault opens: 0 bad. **Not published:** the public page and the artifact stay at 4438.

**Release build 4445** (main `5c888fe57`; archive 4,675,637 bytes, SHA-256 `8937d53898a11bcc6bb8fe0d95010533726e816282db109320c856f6a6ff7035`; `demo.wasm` 10,009,647 bytes, `4be24ed00d5c51224bac2ab399e9c1290de3c175f9981d9965ea439575e8a905`): **not published, for the ask of a 2FA code came late.** A locked laptop asked, and the phone showed its card after some 20 s in place of 3, if a save had begun 0.8 to 3 s after the vault was opened and the laptop was locked within some 9 s of that: `hand` 2 of 14, the guide's step 8 as well. Halved to `dce1ed51e` (4444), which brought to light a fault of this page's own stand-in for the network: it did not hear the app's word that somebody waits (`hurry`), which the real one obeys. Mended (`bus.blood`): 0.3 s at each of eight moments (`ask.cjs`), `hand` 14 of 14. The real apps have a fault of their own there, of another cause (the app-sync session's). The rest of 4445: 769 checks good in 45 walks beside those three, 81 with keys, `drops.cjs` 383 of 383, the app's page 548 and 24, `host.cjs` 22 and 21, `net.cjs` 28, an older vault and one of 4438 open. The long walk: 23 good and 1 bad in two of four runs, the app's progress standing still at its end for some seconds (the boxes of the activity, "With 1,000 logins").

**Release build 4448** (main `9f0e2cdb8`; archive 4,688,764 bytes, SHA-256 `dc2d2675e053d9b8a16eb5e9356b9b024c05cb59a298b4f065bfcd2f0fa78ba4`; `demo.wasm` 10,028,994 bytes, `b383eb9617673e9285af93889aa77b452f1cf8311d6feff03ff7b0bd7a92d6eb`; Build 720b6323), the page here byte for byte, on the public page (gh-pages `0e1e77c44`) and the artifact since January 1, 2027: `index.html` 781 checks in 45 walks, 81 with keys, 24 long, `drops.cjs` 383 of 383; the app's page 548 in 33 walks and 24 with one device; `host.cjs` 22 in Chromium, 21 in Firefox; `net.cjs` 28; `many.cjs` 8; `storm.cjs` 9 kills, none lost; nothing left of a pasted or an imported password; vaults of December 30 and of 4438 open; the 2FA card after 0.3 s: 0 bad. The public address itself was not loaded from the test machine, which cannot reach it. An experiment, for test vaults only; not an approved release.

**An unlock that hung, 4456 to 4462, never on the public page.** The phone is held up to the laptop's code; now and then the phone stood on its Scan page and the laptop on its code, until Cancel. Cause: from commit `67b86b571` on, the Scan page that opens by itself came while the picture of the code was still being read, and let go of it. Mended in the app (`2614c988c`, in 4463): the page waits for the picture; a test of it was red before. Four walks, three times each, four at once: 4459 3 good of 12, with the mend 12 of 12. In the other apps, by reading alone, an image of a code dropped on a locked window could meet it; a camera not. Not run there.

**Release build 4463** (main `6714d332f`; archive 4,733,447 bytes, SHA-256 `f4db217fba31fbc554a26253423c92f37537b62821c863ccee4467c43040dafd`; `demo.wasm` 10,141,063 bytes, `c38e241938af5ed9d8e9667c5f4eded4f3b8cb1176afdaab1ed23280a4041685`; Build 272e8cf5), on the public page (gh-pages `10ba7dc80`) and the artifact since January 1, 2027, 13:20 UTC: `index.html` 781 checks in 45 walks, 81 with keys, 24 long, `drops.cjs` 383 of 383; the app's page 548 in 33 walks and 24 with keys; `host.cjs` 22 in Chromium, 21 in Firefox; `net.cjs` 28; `many.cjs` 8; `storm.cjs` 9 kills, none lost; nothing left of a pasted password; a vault of December 30 opens; 120 unlocks more with the other device, three at once, none hung, 0.6 s at most: 0 bad. GitHub says it was deployed; the address itself was not opened from the test machine, which may not reach it. 4455 to 4462 were built or tried, and not published.

**Release builds 27.4 and 27.5**, on the public page and the artifact since January 1, 22:08 UTC, and January 2, 2027, 00:44 UTC (gh-pages `7c2f2b735` and `70c51825d`). 27.5: commit `bcaaa37df`; archive 4,770,991 bytes, SHA-256 `a38fefa0b7a6d0940cf705876930896ba4b59079c57476d19f354352ff47f582`, made twice, here and by the release's builder, the same bytes; `demo.wasm` 10,231,674 bytes, `f630e07d26bce3361be30de9e14bbd85d2f1048f9cdd18cffe37b16661a0e3ec`; Build 825562ac. 27.4: commit `94b68af13`; archive `4aaa40daa8e923f5b5109f625993606a1c6dd961e9173e93dc8b58a905119cbe`; `demo.wasm` `61d1937729f8f7147a216a605c7187f3f61ae6aab94d7e49da464a0cf7e276af`; Build b6c68550. On each: 1,329 checks in 78 walks, 24 long, 105 with keys, `drops.cjs` 383 of 383, `host.cjs` 22 in Chromium and 21 in Firefox, `net.cjs` 28, `storm.cjs` 9 kills and none lost, nothing left of a pasted password, a vault of the page before and one of December 30 open, 120 unlocks with the other device and none hung: 0 bad. The app says its number there since 27.4; before, "wasm".

- **Known in both, one check of `many.cjs` bad:** 1,000 logins that arrive at once hold the receiving device for 1.9 s (4463 and 26.64: 0.1 s). `App.linked` opens each record that arrives, to see whether it is a member's save (`core/aside.blood`, `is_save`), 2.8 ms each here, before the job that reads them a few at a time. Nothing is lost. In the other apps, where it is the same thread, not measured.
- Found on 27.3, which had no page: a vault with a key picture could not be finished, for the app counts a saved key only where the system says that it was read back, and the page's stand-in did not. It says so now, **without having read anything back**: a browser tells nothing of a download. The app has the person open one of the two copies after it, and reads that.

**Key pictures of a browser** (`keys.cjs`), each of a vault of its own with a backup; 24 drawn ones, from 256 by 256 to 3,000 by 2,000, PNG and JPEG (the script never came to 800 by 600 and 4,000 by 3,000, nor to stripes as JPEG: mended, and made on 4448: three of three read natively, one of 800 by 600 and two of 4,000 by 3,000; stripes refused as JPEG too), and six of the app's own, in Chromium 159 and in Firefox 162, the page of 4445 with the mended bus: 26 and 26 made, and the four with stripes refused by the app in both. Read by the app's own native code on Linux: 52 of 52, each opens its own backup and none another's. Made smaller (1,280) and into a JPEG of 75: 26 of 26 and 25 of 26 (a small one of Firefox, 480 by 320, not read). The picture's code changed in 4448: nine more made on it, read natively 9 of 9; ten of those before open on it, 10 of 10. A browser's `powf` now and then hides the key one step stronger than glibc's (the core session); by these counts it does no harm. **By the upgrade session,** Linux, Chromium alone, the page of `8bf9899ab`: 26 made in the browser, the key read by the native app 26 of 26, and the backup restored there with its login 26 of 26; the key read by the released 26.6, 26.7, 26.8 and 26.9, 26 of 26 each (the backup was not restored in those). The other way: 26 made by the native app, key and backup taken here 26 of 26, the entries not compared; 12 made by the four released versions, key and backup taken 12 of 12, and not opened to the end, as those vaults want their other key too. Another vault's backup is refused, and noise has no key, everywhere.

**The module's code is made by LLVM 18.1, not by libLLVM 20.1,** whatever `BLOOD_RELEASE_CC` says (seen with `strace` over a whole release build): clang 18.1.3 compiles 1,429 files of LLVM's own language, `wasm-ld` 18.1.3 optimizes and links them; libLLVM 20.1 is opened for the std store only. No C goes into the module.

- `release/build.sh wasm`, a rehearsal, commit `503f45c97`: **twice with empty caches the same bytes**, 4,504,432, SHA-256 `d9ec3773e61d0290cf5625809d443b0ffcd477c18708ace49ee6831b73847753`; `demo.wasm` 9,627,887 bytes, 5 % less than by 0.0.23, SHA-256 `747bacdb98941868802e17ec2a491d5dc7ba3d5681fc780570bdf8a551e36d99`.
- On that archive: the app's page 515 checks in 33 walks and 21 with one device, `host.cjs` 22 in Chromium and 21 in Firefox: 0 bad.
- Not run on it: the page with all devices, `drops.cjs`, pairing, Firefox beyond `host.cjs`, speed. The compiler's own suite is the fork session's and was not reported when this was written. The committed module and the artifact are still by 0.0.23.

## Build it

**For made-up vaults alone:** the page is built with `--opt z`, its crypto too, and nobody has looked at constant time or wipes in that code. Before a real vault goes into it, either that is looked at, or the crypto packages are built at the usual level.

On a new Linux x86-64 machine with Ubuntu 24.04, from a clone of this repository:

```sh
export VT=$HOME/vt; checks/ci/tools.sh; . $VT/env.sh      # the compiler, its std store and the toolkit of release/pins; what is not the pinned bytes stops it. VB_NO_FETCH=1: built here, some ten minutes
export VULTI_APP_NAME="Vulti Blood" VULTI_BUNDLE_ID=org.vulti.blood VULTI_HOST_NAME=com.vulti.blood.host VULTI_ANDROID_ID=org.vulti.blood VULTI_CHROME_ID=- VULTI_EDGE_ID=-
release/build.sh wasm <a new folder outside the clone>    # the archive, SHA256SUMS, BUILT-WITH; it searches itself for anything of a test (release/check.py). Three minutes
```

Nothing else of the machine is used but clang-18, lld-18 and libllvm20 (the script gets them), python3 and git. For work on the page, without an archive: `web-demo/build.sh <a folder for the workspace>` writes `web-demo/page/demo.wasm`.

The tests need node and Playwright with its Chromium:

```sh
python3 web-demo/out.py /tmp/page                      # the app's page as it is published
node web-demo/test.cjs [folder for pictures]           # all devices; ONLY=<walk>; KEYS=only, LONG=only; PAGE=/tmp/page APP=1: the app's page
node web-demo/drops.cjs                                # 383 drops
SMALL=<an empty file system of 40 MB> node web-demo/net.cjs /tmp/page index.html     # no room, a full disk, a lost store, a bad network
node web-demo/storm.cjs /tmp/page index.html 24 1      # the browser killed while it saves: rounds, seed
node web-demo/moves.cjs make|open /tmp/page <folder>   # a vault as files, to and from another version
```

`web-demo/blood/web`, `blood/page`, `blood/shell` and `blood/ui` are put into the build's copies of the app, its shell and the toolkit; `blood/ui_app` and the toolkit are not touched.

## A public link

**Public since December 31, 02:12 UTC, by the owner's word ("Push gh-pages"):** https://vultisig.github.io/vulti-blood/ (all devices) and https://vultisig.github.io/vulti-blood/app.html (the full app), branch `gh-pages` at `a797baf29`, Build `aa3c1eed` of commit `86a94973f`. GitHub says that it was deployed; the address itself was not opened from this machine, which may not reach it. On that build: `index.html` 736 checks in 45 walks, 80 with keys, 23 long, `drops.cjs` 383 of 383; the app's page 515 and 23; `host.cjs` 22 and 21; walks from a subfolder of a plain web server, as Pages has it: 0 bad.

**Now served:** `gh-pages` at `720546325`, Build `b66f5e20` from main `f8e3c27e2`, module SHA-256 `53659b79c3c64bbb6d8b310fcf27286903731eda9173b8fa4d756535de19c7c0`. **From the first push until then both addresses, and the artifact since December 30, 22:26, drew every text and sign four times too large:** the toolkit says sizes in 64ths of a point since its v0.0.26, `draw.js` read 16ths. No suite saw it, for they read the app's tree; nobody had looked at a picture after the change. `looks.cjs` measures now what is drawn, in each run of `test.cjs` and before each publication.

`web-demo/publish.sh` puts `web-demo/page` of a commit there, a commit more each time, never replaced; without `--push` it only shows what would change. It refuses a commit that is not on main, and a page whose memory still holds 8 bytes of a password after both devices are locked (`paste.cjs`: pasted 12 and 24 characters, typed 12, three times each; the page of December 30 fails it). The first push came before these two rules.

- The full app keeps its vaults in the browser under the address `vultisig.github.io`, which every project page of that account shares: another page there could read them. Test vaults only.

- Nothing in it needs `SharedArrayBuffer` or a header of its own. The content policy stands in the page and does not bind the workers; Pages cannot send it as a header.
- Pages picks the compression itself; `.br` files of ours it would not serve as such. So a visitor loads between 3.0 MB (brotli) and 10.1 MB (none). Not measured: this machine may not reach `vultisig.github.io`.
- Read before the first push: the text files, and the texts in both modules, for paths, names, addresses and keys. Nothing but the licence's names, `vulti.org` and format words such as "BEGIN OPENSSH PRIVATE KEY", with no key after it.

## For the site, on the owner's word

Copy `web-demo/page/` to the site as `demo/`, let the server send `.wasm` as `application/wasm` and with brotli, and beside the other button:

```html
<a class="btn" href="demo/">Try Demo App Now</a>
```

A link, so nothing of the demo loads with the landing page.

## The 221 features

Against `reports/handoff/mac/baseline-features.md`. "Works": the app's own code, as on the Mac, and a walk of `web-demo/test.cjs` went there, named beside it (`ONLY=<name>` runs it; KEYS and LONG as in "Build it"). "Not walked": it is in the module and nothing is known against it, but **nobody has tried it in the demo**. Made by `web-demo/rows.py`.

<!-- rows.py -->
| works: **110** | works, not walked: **48** | stand-in: **37** | stand-in, not walked: **14** | not possible: **7** | not in the app: **5** |
|---|---|---|---|---|---|

| | Feature | In the demo | The walk, or why |
|---|---|---|---|
| 1 | "How Vulti works" sheet on the first start | works | forms, by the (?); it does not open by itself at the first start |
| 2 | Choose how many devices the vault gets: one, two or three (three recommended) | works | code, two, three |
| 3 | Name the vault, typed twice, with a warning that the name can't be recovered | works | hand |
| 4 | Make a one-device vault: this Mac with a QR code (and passphrase) or a picture key, both checked before the vault is saved | works | alone (KEYS) |
| 5 | Make a two-device vault with an emergency key | works | hand |
| 6 | Make a three-device vault | works | three |
| 7 | See each step of joining, with the device names | works | three |
| 8 | Join as a new device by scanning the code of the first | works | later |
| 9 | Cancel a setup or any other run half way | works | forms |
| 10 | "No vault on this device. Create one with that name?" (only on a Mac with no vault at all) | works, not walked |  |
| 11 | Identity problem banner, "Make a new key" | not possible | nothing here can make a device's key wrong |
| 12 | "Software key" mark when the Mac has no Secure Enclave key | works | the demo's keys are software keys: the mark is always there |
| 13 | Unlock with another device: this Mac shows the code | works | hand, three |
| 14 | Unlock with another device: this Mac scans the code | works | three: each of the devices scans |
| 15 | Unlock a one-device vault with its picture key; one made before December 30 with its code too | works | alone (KEYS), older.cjs |
| 16 | Unlock by a co-signer (Apple Watch) near by | not in the app |  |
| 17 | A code read from a picture or a dropped image instead of the camera | works | drops, code, two |
| 18 | "Not a Vulti code" for any other code; a note for a passkey sign-in code | stand-in, not walked | the camera's example of a passkey code |
| 19 | The camera opens by itself when another device shows a code to scan | works | later |
| 20 | Allow the camera, or open its settings when it was refused | stand-in | camera: "Refuse the camera" |
| 21 | Show this vault's code again to link one more device while unlocked | works, not walked |  |
| 22 | Lock button | works | rows |
| 23 | Locks after 15 idle minutes (10 more while a question waits, not during a run) | stand-in | system: "15 minutes pass". Ten more for a question: by the app's code |
| 24 | Locks when the Mac sleeps, the screen locks or the account switches | stand-in | system: Sleep, Lock screen, Other account |
| 25 | Locks when the window closes, and quits unless the SSH agent is on | stand-in | closes. With the SSH agent on: not walked |
| 26 | A second copy of the app brings the first to the front and quits | not possible | a page is one copy |
| 27 | Add device locks the open vault first, and the run goes on | works | later |
| 28 | Get: type a site, app or file, one device check, see the login | works | hand |
| 29 | Get finds nothing: "None found", Add, or "Try the full site" | works | gets |
| 30 | Hold Get for half a second: searches what the decoy vault shows | works | gets: held, it shows nothing of the real vault |
| 31 | Reveal and copy from a found card | works | hand, locked |
| 32 | A copied secret leaves the clipboard after 60 s, and at quit | works | clipboard (LONG); at quit: not walked |
| 33 | Get slows down after many misses or many hits | works, not walked |  |
| 34 | Edit a login while locked | works | locked |
| 35 | Get a card, an ID, a Wi-Fi network or a secret key | works | gets, a Wi-Fi network; the others: not walked |
| 36 | Show a Wi-Fi network's QR code from a found card | works, not walked |  |
| 37 | A found file: "Unlock to open"; a file shared with me: Open, Save | works, not walked |  |
| 38 | See the one-time code of a found login, with its countdown | works | hand |
| 39 | Add while locked, from +: login, note, card, file, ID, Wi-Fi, secret key | works | locked, gets: a login, a card; a note's form opens |
| 40 | Drop files on the locked home to save them | works | drops |
| 41 | Scan, Unlock and Add vault buttons; the version at the foot | works | all |
| 42 | Several vaults on one Mac: each opened by its typed name, none of them listed | works, not walked |  |
| 43 | Leave a shared vault from the locked home | works, not walked |  |
| 44 | The list, in letter sections, with a letter grid from 40 rows | works, not walked |  |
| 45 | Search | works | hand |
| 46 | Passwords or Files | works | files |
| 47 | Sort by name, newest, recently changed, label, user name, or retired | works | logins: the menu, and Retired |
| 48 | Show only one kind: passwords, files, 2FA, cards, IDs, Wi-Fi, notes, secrets | works, not walked |  |
| 49 | "2FA by kind" | works, not walked |  |
| 50 | Recently used at the top | works | logins |
| 51 | Several accounts of one site under one row | works, not walked |  |
| 52 | Groups by label or user name that fold; Show more | works, not walked |  |
| 53 | A row's menu: share, decoy, move | works | rows, files |
| 54 | The pill: this vault, shared, decoy, and "with me" | works | member, rows |
| 55 | The + menu | works | files, scans, notes, sshes |
| 56 | "Preparing Get and AutoFill" and "Syncing with your other device" lines | works, not walked |  |
| 57 | How the devices are linked (local, direct or relay), at the foot | works | three |
| 58 | Add a login | works | hand |
| 59 | See a login | works | logins |
| 60 | Edit a login | works | logins |
| 61 | Delete a login | works | logins |
| 62 | Retire a login, and restore it | works | logins |
| 63 | Notes on a login | works | forms |
| 64 | Other addresses of the same login | works | forms |
| 65 | Label, from the list or "Your own" | works | forms; agent: set by an agent |
| 66 | Quick access on or off for one login | works | reader |
| 67 | Password history | works | logins |
| 68 | When and where it was used | works | logins |
| 69 | Open the site | stand-in, not walked | the page says which site would open |
| 70 | Other two-factor way (text message, email, app, key) and where it goes | works | forms |
| 71 | Two devices changed one login: Update, Keep both or Discard | works, not walked |  |
| 72 | Generate a password | works | reader, logins |
| 73 | Choose words (2 to 5), numbers and special characters | works, not walked |  |
| 74 | Strength of a password | works | health; the bar itself: not looked at |
| 75 | See and copy a login's code, with its countdown | works | hand, logins |
| 76 | Add a code with the camera or a picture of the QR | stand-in | camera |
| 77 | Add a code by typing the setup key | works | logins |
| 78 | Remove a code | works | forms |
| 79 | Keep the code split over two devices, or whole on one ("Code on one device") | works, not walked |  |
| 80 | Get a split code: the other device sends its half | works | hand, guide |
| 81 | See the code or the card's CVV here instead ("Show code") | works, not walked |  |
| 82 | Ask the vault's owner for a code (as a member) | works, not walked |  |
| 83 | Add a code from an otpauth link opened on the Mac | stand-in | camera: "Open a 2FA link" |
| 84 | Import codes: Google Authenticator by camera or picture | stand-in | codes |
| 85 | Import codes from an Aegis, 2FAS or otpauth file | works, not walked |  |
| 86 | Create a passkey on a site | stand-in | autofill: made by the app's own `app.fill`, over a made-up website |
| 87 | Sign in with a passkey | stand-in | autofill: the website checks the signature |
| 88 | See that a login has a passkey, and remove it | works, not walked |  |
| 89 | Add and edit a card, with its network | works | forms, scans |
| 90 | Scan a card from a picture | stand-in | scans: only of the page's example picture. No browser reads text in a picture |
| 91 | Add an ID, with date pickers | works | dates: the browser's field for a date |
| 92 | Scan an ID from a picture | stand-in | scans: the same |
| 93 | Add a Wi-Fi network, by hand or from its code | stand-in | camera |
| 94 | Show a Wi-Fi network's QR code | works | camera |
| 95 | Add a private key or an API key | works, not walked | its form opens (sshes) |
| 96 | See, reveal and copy an item's fields | works, not walked |  |
| 97 | Delete an item | works | forms |
| 98 | Up to four photos on an item | works | scans: the picture that was read is kept |
| 99 | Add a file | works | files, drops |
| 100 | A file over 16 MB is refused | works, not walked |  |
| 101 | Preview, open in Quick Look, and export a file | stand-in | files: Quick Look for pictures and texts, by the page. A PDF is given to the visitor, and has no small picture |
| 102 | A file not on this Mac yet says so and is fetched from another device | works, not walked |  |
| 103 | Rename, edit or delete a file | works | papers: deleted; its form opens |
| 104 | Drop files on the list, a folder, or the Dock icon; "Open With" | works | files, drops. The Dock and "Open With": not possible |
| 105 | Add pictures from a file, Photos, or an iPhone's camera | stand-in | papers, alone (KEYS): Photos is a file or an example. "Photo from iPhone" is a file: not walked |
| 106 | Look through pictures: arrows, Left and Right, Esc | works, not walked |  |
| 107 | New note, saved as you type; an empty one goes | works | notes |
| 108 | Format a note: headings, bold, italic, strike, checklist, bullets, numbers, quote, code, link, table | works | notes: bold, checklist; the others not walked |
| 109 | Tick a box and open a link in a note | works, not walked |  |
| 110 | Pictures inside a note | stand-in | papers |
| 111 | A note's menu: move, show in decoy, shared, delete | works | notes: the menu opens |
| 112 | Make, rename and delete a folder | works | files, papers |
| 113 | Go in and out of folders | works | files |
| 114 | Move a file or folder, by menu or by dragging | works | files, both ways |
| 115 | Import passwords from a CSV file | works | scans |
| 116 | Import while locked: the file waits for the unlock | not in the app |  |
| 117 | Move the CSV to the Trash afterwards | stand-in | backup: it leaves the shelf |
| 118 | Take logins from Apple Passwords' "Export to app" | not in the app |  |
| 119 | Export everything as CSV | works | backup |
| 120 | Save an encrypted backup | works | backup |
| 121 | Restore from a backup into the open vault | works | backup |
| 122 | Automatic backup to a folder (one-device vault): change folder, include files, stop | stand-in | alone (KEYS): the folder is the page's shelf |
| 123 | "No backup yet" banner, with Back up and "Not now" | works, not walked |  |
| 124 | Restore on a new device from a backup and the emergency key or another device | works | two, alone (KEYS) |
| 125 | Choose the key's form: a picture, or a QR with a passphrase of 8 or more | works | code, picture (KEYS) |
| 126 | Hide the key in a gallery picture or one of your own | works | picture (KEYS, LONG) |
| 127 | Save the key image: file, drag out, or full screen | works | pulled, code |
| 128 | Check that the saved key works | works | code, picture (KEYS) |
| 129 | "Saved on my other device", and "not saved" banner until checked | works | hand, code |
| 130 | A new key picture goes to the other device | works | picture (LONG) |
| 131 | Make a new code and key (one-device vault); the old key stops working | works, not walked |  |
| 132 | Keep the backup and key: the last pages of a one-device setup | works | alone (KEYS) |
| 133 | Open the vault with the emergency key: scan, choose or drop, then the vault's name | works | code, picture (KEYS) |
| 134 | "Opened with your key": what to do next | works, not walked |  |
| 135 | Add a device after opening with the key | works, not walked |  |
| 136 | Replace a lost device with the emergency key | works, not walked |  |
| 137 | In the decoy, making an emergency key looks the same, but the key is for show | works, not walked |  |
| 138 | Show an entry in the decoy | works | rows |
| 139 | Use retired logins as decoys (on by default) | works, not walked |  |
| 140 | Any other valid name opens the decoy vault; it looks like a real one | works | decoy |
| 141 | What is done in the decoy goes in its own activity | works, not walked |  |
| 142 | Delete vault from the decoy deletes everything on this Mac | works, not walked |  |
| 143 | Choose what is shared: everything, or by kind | works | member |
| 144 | Share or stop sharing one entry | works, not walked |  |
| 145 | Show a share code (QR, Copy code, Send code) | works | member. "Send code": to the clipboard |
| 146 | "Share with ‹name›?" Share or Don't | works | member |
| 147 | Progress of a share, files after | works | member |
| 148 | Take shared logins by scanning someone's code | works | member |
| 149 | Share with another account on this Mac; "Use" or "Not now" there | stand-in | accounts: "Second account" |
| 150 | What a member may see and change: one page per member | works | bots |
| 151 | Remove a member | works, not walked |  |
| 152 | A member's edits and new logins come back to the owner | works, not walked |  |
| 153 | A member edits a shared note, or opens a shared file | works, not walked |  |
| 154 | The vault's devices, with last sync | works | later |
| 155 | Add a third device, or replace one | works | later |
| 156 | Join an existing vault as the new device | works | later |
| 157 | "‹name› will refresh its key" question | works, not walked |  |
| 158 | "SSH keys for two devices will stop working" question | works, not walked |  |
| 159 | Rename the vault | works | more |
| 160 | "Hasn't synced in a month. Still have it?" | works, not walked |  |
| 161 | Where the key is stored | works | settings: "Software" |
| 162 | Delete the vault from this Mac, by typing DELETE | works | settings |
| 163 | Devices sync by themselves when both are open on the same network | works | three |
| 164 | Locked devices sync too: Get finds what the other just saved | works, not walked |  |
| 165 | Sync away from home, over tailcat or iroh | not possible | the devices are in one page: no relay, no other network |
| 166 | After an unlock the link stays open and carries each change | works | three |
| 167 | Files follow the sync, with progress | works | files |
| 168 | A device left behind by a key change is told so | works, not walked |  |
| 169 | Inbox: what arrived, what waits, and the connections with their last try | works | locked: opened |
| 170 | Remind me about unsynced passwords (daily at 10:00, once a save is 12 hours old) | stand-in, not walked | the page says that a reminder is set |
| 171 | "Saved. Joins the vault at next unlock." and the row that waits | works | locked |
| 172 | See the vault's co-signers in Settings | not possible | no co-signer can join: the watch is a sketch |
| 173 | Remove a co-signer (it needs a new emergency key) | not possible | the same |
| 174 | Add a co-signer (Apple Watch) | not in the app |  |
| 175 | Turn the SSH agent on; the line for ~/.ssh/config, with Copy | stand-in | sshes: the switch. A Mac's socket is the page's own door |
| 176 | Menu bar item while the agent is on; opens at login | stand-in, not walked | said by the page; no item in a menu bar |
| 177 | Make an SSH key on this Mac (Secure Enclave, Touch ID) | stand-in | sshes: the key is the stand-in's, in memory |
| 178 | Make an SSH key that two devices sign with | stand-in | sshes |
| 179 | Paste an existing SSH key; copy the public key | works, not walked |  |
| 180 | Sign in to a server with a key on this Mac | stand-in | sshes: the server checks the signature |
| 181 | Sign with two devices: "Sign once", "Allow for 15 minutes", Decline | stand-in | sshes: "Sign once"; the others not walked |
| 182 | Steps to add the extension, per browser | stand-in | more: the steps open; Chrome and Firefox are "there" |
| 183 | Fill a login from the popup or with Shift-Command-L | stand-in | extension |
| 184 | Search and copy in the popup | stand-in | extension |
| 185 | Add or edit a login in the popup | stand-in | extension |
| 186 | "Save?" after signing in with a new password | stand-in | extension |
| 187 | Generate a password in the page | stand-in | extension |
| 188 | Fill a card (vault unlocked) | stand-in, not walked |  |
| 189 | Fill a one-time code; ask the other device or the owner for it | stand-in, not walked |  |
| 190 | Save a 2FA code from the page's QR or setup key | stand-in | extension: by its key; from a picture on the website: not there |
| 191 | Fill on another address adds it to the login | stand-in, not walked |  |
| 192 | Safari extension: the same popup | stand-in, not walked | the same popup; Safari itself: not possible |
| 193 | Only Vulti's own signed helpers may talk to the app | not possible | no other program can reach the page |
| 194 | Turn Vulti on for Safari and apps | stand-in, not walked | the page says what would open |
| 195 | Fill a password in Safari or an app | stand-in | autofill |
| 196 | A warning when the site is only similar; search for another | stand-in, not walked |  |
| 197 | Fill a one-time code (macOS 15 or newer), waiting for the other device | stand-in, not walked |  |
| 198 | Connect Claude Code, Codex or another agent by the bundled helper | stand-in | agent: no helper to install; the same 20 tools |
| 199 | Allow an agent: which logins, for how long | works | agent |
| 200 | Banner while an agent has access; End | works | agent |
| 201 | An agent changes a password: start, fill, commit or abort | stand-in | agent, with the website of the extension |
| 202 | An agent checks that a login still works | stand-in, not walked |  |
| 203 | An agent sorts logins: label, site, user name, second factor, note, retire | stand-in | agent: the label; the others not walked |
| 204 | An agent moves a secret out of notes, converts an entry, adds a secret | stand-in, not walked |  |
| 205 | An agent lists and settles pending saves | stand-in, not walked |  |
| 206 | A bot asks for logins: allow for a day, week, month or year, or decline | stand-in | bots: Phone 2 stands for the bot's computer |
| 207 | Each bot's logins: ask first or always available; end access | stand-in | bots |
| 208 | Reused, weak and to-change passwords, with counts | works | health |
| 209 | Not used in six months, with Retire | works, not walked |  |
| 210 | Change password on the site | works, not walked |  |
| 211 | Check passwords against known breaches | stand-in | health: a list of 20 bad passwords in the page, and nobody is asked |
| 212 | Last 100 events of this vault | works | settings |
| 213 | Settings page | works | settings |
| 214 | On trial: "Use iroh as well as tailcat", with counts of each | not in the app |  |
| 215 | Help topics, and (?) buttons that go after "Got it" | works | help |
| 216 | Vulti Help window (Command-?) | works | help |
| 217 | Docs, Privacy, Terms and Version | works | more: Privacy; help: Docs. From the site's own file, without its pictures; Terms: not opened |
| 218 | Error message in one alert | works, not walked |  |
| 219 | Eleven languages, light and dark | works | tongues: eleven; light and dark by the visitor's system |
| 220 | Window at least 460 by 600; no "New" menu item | not possible | the devices have fixed sizes |
| 221 | Keys: Return for the main button, Esc for Cancel, note shortcuts | works | reader: Escape, Return; a note's: not walked |
<!-- /rows.py -->
