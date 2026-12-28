# AutoFill and the browser extensions: where they stand

27 December 2026. An experiment: nothing ships, no cryptographer has reviewed it. Released app: `3f6bfc16`. **All numbers here are of Linux x86-64;** what a Mac has seen is under Open. Work stopped on 28 December and goes on on the 30th.
Compiler: the fork's 0.0.23. Toolkit `a350b25c`. Sizes in bytes.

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
4. Firefox: its manifest is the app's; not run in a Firefox.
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
