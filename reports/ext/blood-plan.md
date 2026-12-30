# The browser extensions in Blood: plan

30 December 2026, for the owner's order in decision 77. A plan: nothing of it is built or measured unless a number stands beside it.
Source: `extension/` of the released app at v26.9: background.js 97,887 bytes, popup.js 46,453, content.js 11,619, popup.html 30,105. Safari has the same files.

## What the browsers allow
| | WebAssembly | From |
|---|---|---|
| Chrome, Edge | in the extension's pages and its worker, once the manifest says `script-src 'self' 'wasm-unsafe-eval'`; content scripts in their own world have it already. All code in the package | [CSP](https://developer.chrome.com/docs/extensions/mv3/manifest/content_security_policy/), [content scripts](https://developer.chrome.com/docs/extensions/develop/concepts/content-scripts), [no remote code](https://developer.chrome.com/docs/extensions/develop/migrate/improve-security) |
| Firefox | the same word. Mozilla wants the sources of compiled code and a build it can repeat, its tools from the source package or an official package manager. **Our compiler is a fork: it would have to be in that package** | [release 102](https://developer.mozilla.org/en-US/docs/Mozilla/Firefox/Releases/102), [policies](https://extensionworkshop.com/documentation/publish/add-on-policies-faq/) |
| Safari | **not certain before Safari 26**, whose notes mend "wasm-unsafe-eval to not get parsed as a valid CSP keyword". No page of Apple's says that it holds in an extension's manifest: a Mac must show it, on 26 and on the oldest Safari we support | [Safari 26.0](https://developer.apple.com/documentation/safari-release-notes/safari-26-release-notes) |

Not read yet: what each store's reviewers ask about a `.wasm` file in practice.

## What moves and what cannot
| Part | Where |
|---|---|
| The message protocol, the state per tab, which vault, which site, what may be filled where, the save offer, codes, what the popup shows and what a press does | Blood |
| Which box is the user name, the password, a code, a card's number | Blood: JavaScript reads the boxes into a table, Blood says which is which |
| Reading and writing the page's boxes, watching it for a form | JavaScript. WebAssembly has no DOM, and what `scripting.executeScript` puts into a page is a JavaScript function |
| Listening to the browser (`chrome.*`), loading the wasm | JavaScript. The browser calls JavaScript alone, and a worker must have its listeners in its first turn |
| manifest.json, translations | as they are |

No channel cryptography is there to move: the browser starts the native host and talks to it by its pipes. The released extension has no passkeys either: those are the system's.

**The content script stays JavaScript** even where wasm is allowed: it runs in every frame of every page, and one copy of a program in each costs memory for nothing. So no wasm is where a page is.
Between reading and writing the page may change: the JavaScript that writes looks again at the frame's address and at the box, as the released one does.

## The popup: two ways, measured first
1. **Blood says what is shown, the browser's own controls show it.** As AutoFill on the Mac and the iPhone (`core/fill_panel.blood`). Small; a screen reader works.
2. **The app's screens in a canvas,** by the toolkit. The whole app in wasm is 8,803,086 bytes (`reports/wasm/demo.md`); the popup's part alone is not measured, nor is a screen reader in it.

A popup opens for each fill, so its start counts most. I expect 1 to win and would build it; a small trial of 2 gives the numbers first.

### The trial (30 December, Linux, `checks/ext/popup`, branch `vulti-wip/ext-brave`)
The popup's first page three ways: the JavaScript of today; Blood says what to show and the same page shows it (1); the toolkit makes the frame (2). 40 openings each, twice, against the Blood
host and a Blood vault, medians of the two runs in milliseconds.

| | JavaScript | 1 | 2 |
|---|--:|--:|--:|
| Wasm, bytes (compressed) | none | **48,045 (19,932)** | 721,320 (286,798) |
| After the app's answer: Chromium | 0.6, 0.6 | 0.3, 0.3 | 2.3, 2.3 |
| Firefox | 1, 0 | 0, 0 | 3, 3 |
| Edge | 0.8, 0.9 | 0.4, 0.5 | 2.8, 2.7 |
| From the popup's start to usable: Chromium | 27, 27 | 26, 28 | 30, 30 |
| Firefox | 47, 46 | 49, 51 | 50, 51 |
| Edge | 37, 37 | 37, 36 | 38, 38 |

- **The start does not decide:** most of it is the wait for the app's answer, and the wasm loads beside it. In way 1 no difference is seen; way 2 takes 2 to 3 ms more, and that is **without
  painting** the frame or a tree for screen readers, which it would need besides.
- **Size and looks do.** Way 2 has four controls in it so far and is already fifteen times way 1. Way 1 is the released popup's own page, so it looks the same because it is the same.
- So: **way 1.** Both numbers of size are of a first page, not of the whole popup: they will grow. With way 1 the zip would be some 20 kB larger to begin with.
- Not measured: Safari, a Mac, the worker's start after it slept, memory.

## The bar
- The released extension's unit checks (98 with ours) and its 174 sites, open and locked, with two vaults, in Chromium and in real Edge, against the Blood host and a Blood vault. Firefox when one can be had.
- Broken copies that each check must notice.
- Start of the worker after it slept, popup to first picture, Get from click to filled box, memory: beside the JavaScript one, same machine.
- Zipped size beside the JavaScript one (70,762 bytes ours, 91,151 the released 26.9). **It will be larger:** the one rule moved so far went from 582 bytes to 9,952 (`report.md`).
- `storage.session` holds the same things as the released one, no more. Copies in wasm memory are wiped; JavaScript's strings cannot be, there as here.
- Beside the released extension: own ids and host name, each filling for its own app alone, both on in one browser.

## Order
1. Trial: the worker with a wasm that only answers `status`; its start and size; the popup both ways. **Then a word on whether to go on.**
2. The protocol and the state. 3. The boxes. 4. The popup. The JavaScript one ships until all of the bar is met.
5. Safari: the same files, on a Mac, through the queue.

## Needed
- From the owner: `archive.mozilla.org` allowed, for a real Firefox; whether an older Safari may keep the JavaScript one if wasm does not run there.
- From the release session: one place for the extension's source. Mine to propose: `blood/ext/browser`, the released files at one commit with our changes in, in place of a patch over a clone.

## Decided (30 December, decision 71): stop here
The JavaScript ships. The branch `vulti-wip/ext-boxes` stays as the proof of what is possible and what it costs. In place of a shared program there is one list of the messages, which both sides are
held to (`report.md`). Corrected the same day: step 1 was measured against our JavaScript, `blood/ext/browser`, and not against 26.9's files, as this page said first.

## Step 1, done and measured (30 December, Linux, compiler 0.0.23, branch `vulti-wip/ext-boxes` e60fc6566): which box is which, which hosts belong together
The JavaScript extension stays the one that ships. `blood/ext/boxes` has the rules; `build.sh EXTENSION TO` puts them into a copy. A page function lists what a frame has (no value of a box; the
user name and the code only as a length), the worker asks the wasm, a second page function looks at the boxes again and types. Pressing the button stays the released JavaScript, cut from the same file.

| Bar | Result |
|---|---|
| Against the page functions of our JavaScript, `blood/ext/browser`, on the same live page, Chromium | 174 sites with their steps and frames: 205,600 answers, **0 differences**. 8,000 made-up forms: 400,000 answers, **0** |
| Host rules | 4,278 answers on 46 hosts, **0 differences** |
| Copies with one fault | **17 of 17** noticed. At first 15: one needed a list of months written 01 to 12, which the made-up forms now have; one was no fault and another took its place |
| 174 sites, extension and app | Chromium **174** at once, Edge **174**, Firefox **173** and `s099` in three tries of three by itself |
| Vault locked | 131, in Chromium and Firefox; the other 43 are the same that today's extension fails (they need an open vault) |
| Two vaults; the worker's own checks | 12 of 12 in Chromium and Firefox; 98 of 98 (the four functions that fill are stand-ins there) |
| Zip as the stores get it, at most 150,000 | **137,088** (today about 92,000). Without comments 116,484 (today 74,020). The wasm: 103,848, compressed 43,049 |

Milliseconds, medians of each run, today's and then this one:

| | Chromium, today | with Blood | Firefox, today | with Blood |
|---|---|---|---|---|
| The popup's first question to the worker | 15.6, 12.8, 16.1, 15.8 | 12.9, 19.7, 14.8 | 36, 36 | 36, 42, 33 |
| The same, the worker asleep | 22.6, 20.2, 23.6, 22.0 | 21.7, 27.0, 20.9 | 49, 57 | 57, 61, 51 |
| A login into the page | 19.2, 19.6, 19.6, 18.5 | 20.1, 24.4, 20.0 | 39, 42 | 44, 44, 37 |

- Within the spread of the runs, but a fill is likely 1 to 2 ms slower: it goes into the page twice. Chromium's fourth run with Blood gave no worker times: the page's script had woken the worker
  before the question; the measure now ends it again. Firefox was measured before one last change (the wasm is loaded while the app is asked).
- **One source is not reached by this step.** Nothing else uses these rules today: on the Mac and the iPhone the system says which box is which; Android has rules of its own (`Form.java`), as the
  released app has, and they differ (a row of code boxes is 4 to 8 there, as many as the code has digits here). Which hosts are one site is already the app's answer, asked over the pipe.
  So the rules are written twice until the JavaScript goes, and once after it.
- JavaScript went from 59,178 to 54,151 bytes in `background.js`; the content script still has its own signs for a CVV and a sign-in.
- Differs by intent: a box that the page hid between the two looks is not typed into, and one that it added in between counts as left for the user, so the form is not sent.
- Not measured: Safari, memory, Edge's times.
