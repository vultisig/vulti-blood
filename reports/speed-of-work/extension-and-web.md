# The extension and the web app: how fast, beside what is released

2026-12-31, Linux, 4 fast cores, headless. Made-up sites and logins. Tools on `vulti-wip/speed-rows` 6a6c606a0.

## The browser extension beside the released 26.9

Both under the released driver's stand-in for the app, which answers at once: what differs is the extension alone. Two browsers beside each other, in turns, 40 rounds.
Milliseconds, median / 95 %. Main at 4da3af393; its source is `blood/ext/browser`, JavaScript as the released one.

| | Chromium 159, released | ours | Edge 159, released | ours | Firefox 162.0.2, released | ours |
|---|---|---|---|---|---|---|
| Popup's start to the site's login ready to be pressed | 36.1 / 52.8 | 35.7 / 48.1 | 41.3 / 50.9 | 41.2 / 55.1 | 47 / 65 | 46 / 60 |
| the same, when the browser had ended the worker | 42.3 / 55.2 | 43.1 / 54.4 | 49.8 / 67.3 | 47.7 / 62.6 | not run | not run |
| Get pressed to the password in the page's box | 9 / 11 | 9 / 11 | 9 / 13 | 10 / 12 | 13 / 15 | 13 / 18 |
| Scripts on a page with a login, theirs among it | 7.2 / 9.2 | 6.8 / 8.9 | 7.9 / 10.7 | 7.7 / 10.4 | not run | not run |

**No difference that these runs can show, in any row.** Not in it: the app behind it and native messaging (`where-it-is-slow.md` has those), Safari, a person's own browser with
other extensions. The zip is 8 % larger than the released one (98,846 bytes, 91,151): background.js by 7,353 bytes and popup.js by 1,620, unzipped.

    python3 checks/ext/speed.py CLONE_OF_VULTI_AT_V26.9 [--browser PROGRAM | --firefox PROGRAM]

Edge: Microsoft's package 159.0.4402.72-1, SHA-256 `1cb6ff43d6bb9cb388353a1bc905a04c758bcb22a82aae6e7f1cef5ed8e159ea` (the repository's index). Firefox: Mozilla's archive,
`3d49013a713e8b3d17782bfc691fc1990f8a29b95c6548b6916b9c7a15106a31`.

## The web app

There is no released web app. So: the app itself with 1,000 logins, and the largest part of it beside the Rust.

**With 1,000 logins** (`node web-demo/speed.cjs`, Chromium, laptop and phone in one page and so on one thread; milliseconds):

| | until done | stood still: no picture, no press heard |
|---|---|---|
| The page to its first picture | 248 | |
| The CSV read and shown | 99 | 25 |
| Imported | 4,430 | 4,116 |
| Opened by both devices, three times | 3,892, 3,404, 3,925 | 3,739, 3,268, 3,767 |
| A letter in Search | 16 | 575, some work after the opening |

**What it is** (a profile of one opening): four fifths of it is the opening of each login, and three quarters of all is one thing, the P-384 key exchange, once for each login and
device. WebAssembly has no multiplication of 64 by 64 bits to 128, so each of them is a call of a helper there; the same code takes about a fifth of the time as a Linux program.

**Beside the Rust, in wasm** (`checks/web-speed/run.sh`): one P-384 key exchange, the `p384` crate 0.14.0 of Vulti's own Cargo.lock at its fastest setting, and `blood/p384`; nine
series of 200 in turns, each answer checked against OpenSSL's:

| | median ms | against the Rust |
|---|---|---|
| Rust, opt 3 | 2.29 | |
| Blood, as the web app is built (`--opt z`, small) | 2.32 | 1.01 |
| Blood, `--opt 3` | 1.55 | 0.68 |

So the web app is slow with many logins because of the method and the machine it runs on, not because of the port. ML-KEM and the rest are not compared in wasm.

**Building the whole app for speed is not the answer:** `--opt 2` and `3` make the module 15.9 and 16.7 MB in place of 10.0 (packed 6.0 and 6.2 in place of 4.1) and an opening
took 3,305 to 3,663 and 3,000 to 3,528.

**What would help, for those whose files these are:**

1. *The standstill* (the web session): the opening already goes by pieces (`open_next`), but in the page all pieces run in one step. One piece for each step, and pictures and presses
   come in between; it takes as long, and nobody sees a frozen page. The import the same.
2. *The time* (the core, and a cryptographer to read it): `shares/p384_*.blood` alone built with `--opt 3`, if the compiler can do that for one package; by the table above that takes
   a third off three quarters. Or limbs of 32 bits for wasm, as the Rust has them there. Both leave the numbers as they are; the second is new code in a primitive, so it is written
   here and not done.
