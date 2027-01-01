# The browser extension against the bar: rows F, U, I, S, P, L, M, R, D of Chrome, Edge, Firefox; V of Safari

1 January 2027, Linux x86-64 in the cloud, scripts and no person. Chromium 159.0.8154.112, Edge 159, Firefox 162.0.2. Made-up apps, sites and logins.
"Released": `extension/` of vultisig/vulti v26.9 (`fd40ba83`). Ours: `vulti-wip/ext-bar`, one commit (1b5557dbc), on main since 17cc68eca (4447): what main has, and four mends (below).
The tool for most rows: `checks/ext/beside/run.mjs CLONE BROWSER [--firefox] PART...`, both extensions in the same browser with the same answers of an app of its own (`app.py`).
The popups beside each other: `popup-beside.png`. **No store, no Mac, no real app of 26.9 and no person is in any of it.**

| Row | Run | Chromium | Edge | Firefox |
|---|---|---|---|---|
| F | `checks/ext/test.sh CLONE`: 98 released unit checks, the messages, which box is which on the released sites | exit 0, 98 of 98 | the same files | the same files |
| F | the 174 released sites, vault open (`checks/ext/chrome/run.py`) | 174 | 174 | 174 |
| F | two vaults; a code on another device | 12 of 12; 16 of 16 | not run; 16 of 16 | 12 of 12; 15 of 15 |
| F, L | each page of the popup, Add and eleven languages with it, beside released: boxes, words, letters | 204 of 204 | 204 of 204 | 34 of 34, English alone |
| L | with released's colours and icon put into ours: the same picture | 204 of 204 (192 byte for byte) | 204 of 204 (138) | no pictures |
| U | `both`: the two in one profile; each fills, asks and saves with its own app alone | 18 of 18 | 18 of 18 | 17 of 17 |
| I | `update`: released 26.9, then the store's package of ours with the released names, 27.0, over it | 12 of 12 | 12 of 12 | 12 of 12 |
| I | `update --crx`: the same through the browser's own updating, a signed package from an address | 12 of 12 | 12 of 12 | does not apply |
| M | `faults`: the app killed before and while it answers, half an answer, no JSON, a false length, silence, 2 s late, no program; no network; the profile's disk full | all as released | all as released | all as released |
| M | `odd`: odd answers of the app and presses at random; then Get while the page goes to another site, 30 times each | 1,000 rounds, 0 errors; 0 filled there | 250; 0 | 100; 0 |
| S | `secrets`: storage, the profile's files, consoles, memory 5 s after the tab closed | as released | as released | as released |
| P | popup asked for until Get can be pressed, ms: ours / released | 337 / 336 | 356 / 351 | 118 / 117 |
| P | Get pressed until the password is in the page, ms | 34 / 35 | 40 / 38 | 61 / 60 |
| R | `reader`: what the browser gives a screen reader, 17 pages; a name on each thing to press | as released; 92 of 92 | as released; 92 of 92 | not run |
| D | the commands of TEST-NOW "Extensions" in an empty home, from a new clone of 2375bfc6 | the release session's own sum, `76f3c498…` | the same file | `3d2a8fa0…` |

Each part has a copy that is broken on purpose, and it is noticed: ours with the released host (8 checks fail), no name on Back (23), another word in the search box, the page's host not looked at again (2 wrong fills in 30).

**Other than released, on purpose:** the colours and the icon; the line that names the key, Alt+Shift+L (Chromium keeps the released one for itself, so there it says nothing); while a code is on another device the button is Get, not Fill.

**What the numbers do not say**
- S: nothing is kept for good, in files or in a console. Copies in the browser's memory are in the range of released's, and vary by chance. The clipboard was not looked at: that line of code is released's.
- R: nobody listened with a screen reader.
- P: the app is a Python program here, slower to start than the real helper; only the comparison counts.
- I: the store keeps the id, so its private key is not ours: `--crx` has one of its own. A login typed and not yet answered at the moment of the update is forgotten.
- U: the released extension spoke to a made-up app, not to the released one.

## Mended here
1. Popup, light: the line between two logins could not be seen, 1.01 to 1 on its card (released 1.16). Now 1.17, dark 1.16. The softer text has the app's present colour. `look` holds both.
2. An answer of the app in another shape than agreed left an error that nobody caught and a popup that stood still. Such parts are left out now (`sound` in `background.js`).
3. Firefox: the popup was 11 to 18 ms slower than released: it started a second helper at once, to hear of an unlock. That begins half a second later now; what changed meanwhile is told at once.
4. `checks/ext/chrome/firefox.mjs` takes a second add-on.

## Safari
V: `mac/ext/plugins.sh --browser blood/ext/browser OUT` with the pinned compiler (565f42c7, its SHA-256 as in `release/pins`), on Linux: the Blood part builds, 3 of 3 tests, its frames 9 of 9; `Safari.m` reads.
The appex itself was built and signed on the Mac with that compiler at c890c5644 (`reports/handoff/mac/QUEUE.md`, "The latest build INSTALLED").

For the Mac agent, a test vault and a person at the Mac; the app with Safari's extension, as `scripts/test-now/mac.sh` makes it. What is seen, in words, for each:

| | Row | Do | Wanted |
|---|---|---|---|
| 1 | F | Safari, Settings, Extensions: on. A login page: Get; two logins: the list; Add, Generate, Save; a card; a 2FA code | as in Chrome with the same app |
| 2 | F | a code on the phone: Get, close the popup, 60 s, Share on the phone | in the page within about a second; never "did not answer" |
| 3 | U | the released extension on too: Get in each on one page | each fills from its own app |
| 4 | M | quit the app, Get; then `kill -9` of the app while its question is up, Get again | the app starts by itself; the popup says so or fills, and does not stand still |
| 5 | L | both popups side by side, light and dark, one picture each: home, a login, Add | the same but for the colours |
| 6 | R | VoiceOver (Command-F5), Tab through home, a login, Add | each button says its name |
| 7 | P | a film of the click until the popup is there, five times each, ours and released | no slower |
| 8 | S | `log show --last 10m --predicate 'process == "VultiSafari"'` after 1 and 2 | no password, no code |
| 9 | E | `stat -f %z` of both extensions' programs; `codesign --verify --deep --strict` of the app | the sizes; no fault |
Row I in Safari needs a build with the released ids: not before the owner says so.
