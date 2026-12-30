# AutoFill and the browser extensions: where they stand

27 December 2026. An experiment: nothing ships, no cryptographer has reviewed it. Released app: `3f6bfc16`. **All numbers here are of Linux x86-64;** what a Mac has seen is under Open. Work stopped on 28 December and goes on on the 30th.
Compiler: the fork's 0.0.23. Toolkit `a350b25c`. Sizes in bytes.

## 30 December: where it stands
On branch `vulti-wip/ext-two-vaults` (db36cbd92), not on main yet. Linux x86-64, compiler 0.0.23. **Not run: a Mac, an iPhone, Safari, the installed Linux package, 0.0.27.**
The bar is the released 26.9 now. The extension is `3f6bfc16`'s with the released changes of 26.7 to 26.9, in `blood/ext/browser`.

| 26.9's own sites and checks, against the Blood host and Blood vaults | Chromium | Edge 159 | Firefox 162.0.2 |
|---|--:|--:|--:|
| Vault open, 174 sites | 174 | 174 | 173 at once, 1 (`s019`) three times of three by itself |
| Vault locked, 122 sites | 121 at once, 1 (`s148`) three times of three by itself | 122 | 122 |
| A device with two vaults, 12 checks | 12 | 12 | 12 |

The Edge numbers and the locked Chromium ones are of the branch before its last rebase, as are the Firefox ones. 26.9's unit checks with ours beside them: 98 of 98. AutoFill through C: 73 of 73 (Mac),
109 of 109 and 73 of 73 (iPhone). The app's tests before that rebase: 775 of 775.

- **Edge and Firefox had not run before.** Edge: `packages.microsoft.com`, 159.0.4402.72, SHA-256 of the .deb `1cb6ff43d6bb9cb388353a1bc905a04c758bcb22a82aae6e7f1cef5ed8e159ea`. Firefox: `archive.mozilla.org`,
  `firefox-162.0.2.tar.xz`, SHA-256 `3d49013a713e8b3d17782bfc691fc1990f8a29b95c6548b6916b9c7a15106a31`. In Firefox the frames of a page shared one process, for the test's sake; for a person they do not.
- **`s019` explained:** the login typed by hand was kept each time; the check looked at the popup a tenth of a second after it opened, before Firefox had drawn the offer. With a second: 48 of 48,
  where 5 of 48 had missed it.
- **Brave on a Mac** (the Mac session's run): `s050`, `s053`, `s062`, `s075` signed in and were counted as failed by a rule of the check that is mended since. The 16 sites of agents and sign-ups were not
  judged at all in the mode that was used, and counted as failed: the same mode fails the same 16 on Linux, and with the messages 29 of 29 pass there. `s167` failed once, at a load of 122, and passed in the other run.
- **Found and mended:** no browser was told of the app until somebody pressed a button in Settings (since `fcccac0e`); on Linux none was told at all, and the extension was not installed;
  a panel that died could keep the two vaults from ever changing places.
- **New, as 26.9 has it:** which vault a row is of, and the other one brought forward from the popup; AutoFill holds the vault in front, wears its colour and has 26.9's words;
  the Mac's own suggestions of passkeys and codes follow the vault. The last three are read and tested on Linux alone.
- **Not there yet:** on the iPhone, codes that need another device, and the system's list of suggestions.
- Sizes, zipped the same way: ours 70,762 bytes, about 92,000 with its comments; the released 26.9 by its own script 91,151.
- Mozilla's own checker (`addons-linter`): 0 errors and 7 warnings, the released one's 7.
- One of the broken copies was let through on the branch (the vaults changing while AutoFill asks) and one no longer broke anything: both were mended in the check and are being run again.

The extensions themselves in Blood: `blood-plan.md`. To try it: `try-it.md`. What follows is of 27 December.

## In short
- **Chrome works against the Blood app.** The released app's own browser test passes on all 172 of its made-up sites, with a real Chromium, our extension, the real
  native host and a real Blood vault: codes from a second device, a member's codes, an agent's sign-ins and cards among them.
- **It found three faults in our port,** and reading beside it found two more. All five are mended on main.
- **AutoFill** passes its 60 checks through C, and now can share one library with the app. AutoFill itself has not run on a Mac.
- **The two helpers are 60 and 54 % smaller** and the native host is as fast (`vulti-mcp` was not timed).
- **All of it is on main** (`82185b0`, `70af218`), the patches too.

## Chrome (`checks/ext/chrome`)
| Run | Result |
|---|---|
| The released extension with its stand-in app, as the measure | 172 of 172 |
| Ours, vault open | **172 of 172**: 171 at once, one (`s050`) failed once and passed three times of three by itself |
| Ours, vault locked, the sites that a locked vault can serve | **122 of 122** |
| Ours with nothing between Chromium and the native host, judged by the sites alone (54 sites; before the last rebase) | 54 of 54 |
| Broken copies | 9 of 9 caught |
| The app's fast tests with the patches, on main at `5bd6786` | 557 of 557 |

What was changed in the released test, and nothing else: the extension and the app behind it; a real QR code where theirs is a drawing that nothing can read; the
sites wait until the vault is there and the agent has its yes; and the **next** 2FA code counts as right too. With two seconds left the extension fills that one, which
a real app sends and the stand-in does not. Started at second 26 of 30, the old rule fails and the new one passes.

In two earlier runs one other site failed in the same way each time: signed in, the code not seen by the test. The rule above explains those at the turn of the
half minute. That `s050` is one more of them I have not shown.

### Faults of our port
The first, second and fourth by the browser; the other two by reading.

| Fault | Now |
|---|---|
| A device that has only logins shared with it told the browser "No vault" | it fills, finds, and its saves go to the owner |
| Logins shared with a device were not found by a browser or AutoFill | both look there too |
| What another device sent while this one was locked was not used by a browser's or AutoFill's lookup | used first, as for Get |
| "Save 2FA code" read only a clean picture of a code, not one on a page | ZXing in Blood reads it (`blood/pkg_zxing`), 155,648 more in the app with all of the patch |
| The app opened no socket for Safari's extension (row 192) | it does |

## Safari
`mac/ext/safari/Safari.m` is the class, `blood/ext/safari` its Blood part: the app group's socket, the app started when it does not answer, never for what a page asks
by itself. 3 tests of 3. Its library is 95,104 on Linux. The page part is the same files as Chrome's. Not run in Safari by anyone.

## The browser's own logic, and WebAssembly (decision 58)
Everything the app decides for a browser is Blood already: which login, which site, codes, saves, the native host. What is left in the extension is its JavaScript.
**It stays JavaScript.** The owner's condition was "if it measures no slower and no bigger", and it is much bigger:

- Of `background.js` without its comments (67,534 characters) about 4 % needs neither the page nor the browser. The rest reads and fills pages, or calls the
  browser, which WebAssembly cannot do: each step would go through JavaScript all the same.
- The largest part that could move, the rules on hosts, was written in Blood and compared (`checks/ext/wasm`): the same answers for 200,000 pairs of hosts, a broken one noticed.

| | JavaScript | Blood in WebAssembly |
|---|--:|--:|
| Bytes (compressed) | 582 (365) | 9,952 (4,715) |
| "May these two be one site" | 540 ns | 210 ns |
| "Is it a site shared by many" | 72 ns | 456 ns |

It would also need `wasm-unsafe-eval` in the extension's manifest, which the released one does without.

## iPhone
AutoFill and the share sheet: `ios.md`. Written and tested on Linux, not yet compiled by Apple's compiler.

## Sizes
| | Before | After | |
|---|--:|--:|---|
| Native host, Linux | 302,240 | **121,304** | a message through it: 6.4 ms before and after |
| `vulti-mcp`, Linux | 321,136 | **146,464** | an empty Blood program is 52,032 |
| Browser files | 260,894, and once more for Safari | **190,162**, once | comments and blanks only; each script parses to the same tree. All 172 sites pass with these |
| The Chrome zip | 87,706 | **68,508** | |
| App and AutoFill's program, Linux | 14,544,744 + 4,251,568 = 18,796,312 | **16,216,144** | one library and a program of 14,520 |
| AutoFill's translations | 1,277,839 | **0** | the app's pack of 221,339, if the sandbox allows it |

- The Swift helpers are 76,400 and 96,040 on the Mac, where ours were 338,160 and 355,040. Ours on the Mac now: not measured. They will still be larger: the rest is Blood's own runtime.
- The one library costs 1.7 MB more code than the app alone, so it saves 2.6 MB and not the whole 4.3. `--lto full` takes 261,440 more off it and was not tested further.
- Its start on Linux: 2.24 ms against 2.13. The app's walk through it: 489 lines good and 0 bad, as without. **The Mac decides:** the extension then loads the app's
  frameworks too. If a person can feel it, it stays two programs.
- **The owner's Chrome zip:** made from `3f6bfc16` by the released script it is 86,047 bytes. The store's pictures beside it are 1.8 MB. I have not seen his copy.

## The smaller helpers
They no longer use `std`'s sleep and its running of programs, which brought the thread pool, its profiler and more; two plain C calls do it (`relay/plain.blood`).
Against the released Rust relay: 600 sessions, 14,704 messages and lines, **0 different**; 200 messages to `vulti-host`, 0; starting the app and giving up after 20 s, 0; memory after a
relayed secret, 0 left. Not run: the comparisons with the Swift ones, which need a Mac (`mac.md`, 4). The rules for downloads: the crates of the lock files, from crates.io.

## Open
1. **The Mac** (`mac.md`). Seen there on 28 December, by the Mac agent, in scratch copies: the one library builds (18,322,816 bytes), loads under the hardened signature, and the app unlocks,
   saves and locks from it; the app reads `words.pack`; Safari's extension compiles and signs (355,245 bytes), its 3 tests pass, its socket is made and refuses a stranger.
   **Not seen:** AutoFill at all, Safari or Chrome with a person, whether the one library starts slower, and whether AutoFill may read the app's `words.pack`.
2. **From the owner:** development profiles on team 243DQ8379V: two for the Mac (`mac.md`), and for a real iPhone `org.vulti.blood.autofill` and `.share`.
3. AutoFill has no icon of its own; whether System Settings shows one is for the Mac to say.
4. Firefox: run on 30 December, above.
5. **iPhone** (`ios.md`): Apple's compiler has not seen it; the app does not embed it yet and still has stand-in keys; codes that need another device are missing.
6. Passkeys in a browser are the system's, as in the released app: the extension has none.

## Again
```sh
export BLOOD_SRC=… BLOOD_STD_STORE=…
mac/ext/plugins.sh --browser V/extension PLUG                          # V: vultisig/vulti at 3f6bfc16
checks/ext/chrome/build.sh OUT && python3 checks/ext/chrome/run.py V OUT --extension PLUG/browser --jobs 5          # 3 minutes
python3 checks/ext/chrome/run.py V OUT --locked --kind login --kind 2fa --kind change --kind reset --kind otp-setup --jobs 5
checks/ext/wasm/run.sh V/extension NEW && ios/ext/check/test.sh NEW2 && ios/ext/check/broken.sh NEW3
checks/ext/chrome/broken.sh V OUT                                      # 9 minutes
mac/ext/one/build.sh ONE linux && VULTI_STAND=$(mktemp -d) ONE/fill-test && blood/ui_app/walk.sh ONE/walk-app NEW
```
