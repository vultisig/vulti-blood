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
