# AutoFill and the browser extensions: plan

An experiment: nothing ships, no cryptographer has reviewed it. 27 December 2026. Released app: `3f6bfc16`. Ours: main at `1440989`, toolkit `a350b25c`,
the fork's 0.0.23. Bytes. "Linux" is x86-64, stripped, measured today; "Mac" is `baseline-mac.md`'s arm64. The two are not comparable byte for byte.

## In short
- Most of it exists. AutoFill's rules, screens and class are written; the native host and the app's side of every browser request too.
- **Missing: Safari.** The class is a probe with a socket of its own, and the app opens no Safari socket (row 192).
- **Never shown: a real browser.** Nobody has run the extension against the Blood app. That is the first work.
- **Size: the AutoFill extension is the prize.** It carries a second copy of the core and of the translations, about 5.5 MB together.

## What is there
| Part | Built | Stand-in | Missing |
|---|---|---|---|
| AutoFill: list, search, look-alike warning, codes, a code from the other device, passkeys made and used | `core/fill`, `core/fill_panel`, `mac/ui-shell/extensions/AutoFill.m`; 60 of 60 checks through C on Linux today | system, keychain and Touch ID in those checks | any run on a Mac; it needs a profile |
| QuickType bar | as released: macOS is given passkeys and logins with a code, not passwords (`ui_shell.listed`) | the system's store | a run on a Mac |
| The store it reads while locked | `quick.bin` in the app group, the quick key under Touch ID | software keys | a run on a Mac |
| Credential exchange (import from Passwords) | no | | declared by the released extension, handled by its app in Swift |
| Chrome extension | the released files with the experiment's key, name and host (`extension/own.py`). It has no passkeys: those are the system's | a fake app in the released app's own browser test | a run against the Blood app |
| Native host, `vulti-mcp` | `blood/helpers`, held against the Swift | | size |
| Safari extension | the page part is the same files | `Safari.m`: own socket, never starts the app | the app's socket, the real class, `org.vulti.blood.screens.safari` |

## Sizes
| Part | Released, Mac | Ours, Mac | Ours, Linux |
|---|--:|--:|--:|
| AutoFill's program | 9,229,520 | not built | 5,323,344 with its test program; 4,180,784 as a library |
| AutoFill's translations | 1,277,839 | the same files | 1,277,839 |
| AutoFill's icons | 630,604 | none | none |
| Safari's program | 78,792 | not known alone (218,196 the whole probe) | cannot be built |
| Browser files, in the app and again in Safari | 260,852 twice | 260,894 | 260,894 |
| Native host | 76,400 | 338,160 | 302,800 |
| `vulti-mcp` | 96,040 | 355,040 | 321,696 |
| The app's program | 44,261,656 | 15,552,416 | 14,975,688 |

**The Chrome zip is small: 86,047 bytes**, made from `3f6bfc16` by the released script: 20 files, 260,447 unpacked. `background.js` 95,187, `popup.js` 42,534,
`popup.html` 25,556, eleven languages 74,676, icons 11,925, `content.js` 9,421. No library and no program. What is large beside it are the store's pictures
(1,816,060), which are not in the zip. I have not seen the owner's own copy of the zip.

## Work
1. **Chrome against the Blood app.** The released app's own browser test (`flows/drivers/sites.mjs`: 172 made-up sites, real Chromium) passes 172 of 172 with the
   released extension and its fake app, run here today. The same sites are then run with our extension, Chrome's real native messaging, the Blood host and the Blood
   app's side over a test vault. Same expectations, exact counts, broken copies. What a second device or a picture needs is counted apart if it cannot be driven.
2. **The extension's files smaller.** Comments and blanks taken out with the parser inside Node; the two must parse to the same tree. First try: 147,142 to 91,305.
3. **Safari whole:** the class with the app's socket and the start of the app; the app's side as a patch.
4. **The helpers near the Swift's.** 97 % of each is Blood's runtime. Two calls bring it: a sleep (170 KB) and starting a program (200 KB). Both have a plain C call.
5. **One copy of the core.** The app's whole program as one library in the bundle, with the app and the AutoFill extension as thin programs over it. The app's
   program has every function AutoFill needs. What it costs in start time decides: a person's speed goes first (decision 56). Measured on Linux, then on the Mac.
6. **One copy of the translations:** the extension reads those of the app round it; the browser files are kept once, in Safari's extension, and the app
   installs Chrome's from there.
7. **For the Mac:** targets, entitlements, profiles (team 243DQ8379V, ids under `org.vulti.blood.screens`), as text for the queue.

No cryptography, format or key handling is touched. Nothing is downloaded. Changes outside `blood/ext`, `mac/ext`, `checks/ext`, `reports/ext` go as patches.
