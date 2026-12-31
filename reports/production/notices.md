# Whose work is in each app, and the iPhone's privacy manifest

2026-12-31, on main `73545c3d3`, branches `vulti-wip/linked-notices` and, for Android, Wear, Linux and Windows, `vulti-wip/linked-notices-2`. Linux only: **no Mac, iPhone or watch has built or shown any of it.** Nothing was uploaded or sent to a store.

## One list, held to the programs

`THIRD-PARTY-NOTICES.md` stays the one text. `checks/notices/parts.txt` says for each of its 39 rows which apps link that work and by which of Blood's function names it is known in a program. `checks/notices/parts.py` makes an app's own copy from the two, and compares a program with it:

- something is linked that nobody told of, or whose row this app lacks: **the build stops**;
- a row for what is not linked: said by a build on a Mac, a fault in `linked.sh`.

| | In the package | Shown | Compared when |
|---|---|---|---|
| Mac | `Contents/Resources/Notices/`: the notices, `NOTICE`, `LICENSE`; 26,679 bytes | Docs, "Open-source components", as the released app | `app.sh` (its linker's map); `mac/ext/one/build.sh`, if the library still has names; `linked.sh` |
| iPhone | the app's root, the same three | the same page | `ios/ui_shell/build.sh`, `ios/ext/build.sh`, `ios/lab/project.sh`; `linked.sh` |
| Apple Watch | `words/` in the watch app, whichever project builds it; its notices 10.7 KB | nowhere, as the released one | `watch/drop-in.sh`; `linked.sh` |
| Wasm app, published page | beside the page: `THIRD-PARTY-NOTICES.md`, `NOTICE.txt`, `LICENSE.txt` (`publish.sh`, `out.py`). **The public page has them after its next publishing** | the same page | `web-demo/build.sh` |
| Android | `assets/`: the three files | the same page | `linked.sh` |
| Wear | `assets/`: the three files | nowhere, as before | `linked.sh` (the core's library; the rest is the released app's) |
| Linux | `/usr/share/doc/vulti-blood`: the notices and `NOTICE`; the Apache words in `copyright`, as before | the same page | `linked.sh` |
| Windows | beside the program: the notices, `NOTICE`, `LICENSE.txt` | the same page | `linked.sh` |

The page in the program holds the rows of its own app, 17.7 KB in the place of 24.

## Runs

| What | Result |
|---|---|
| `linked.sh`: the eight programs compiled with the pinned 0.0.27, up to their linkers | names of functions: iPhone 26,828, Mac 28,597, wasm 15,445, watch 8,974, Linux 28,249, Windows 31,428, Android 26,206, Wear 9,141: **0 faults both ways** |
| `parts.py blood`: every file that Blood's own notices name at the pins of compiler and toolkit | 40, each with its row, or known as tests or as not linked |
| `broken.sh`: notices, table and programs with one thing wrong | 20 checks, all as they should be |
| `apple-store/check.sh`: the manifest tool on made-up iOS programs, broken ones among them | 28 checks, all as they should be |
| The page's own test (`help_components_tests.blood`) in a workspace made for the Mac | 1 of 1 |
| `bundle.sh --no-sign`, `out.py --host` | the files are there |

The browser extensions' packages carry the whole file, as before: none of it is in them but this repository's own work. Not compared: the helpers (`vulti-mcp`, `vulti-native-host`), which are made of the same packages, and what is not Blood (wgpu-native, NSIS, the toolkit's C and Java, Wear's Kotlin): rows with `-` in `parts.txt`.

What the comparison found in the notices as they were: iroh was said to be in no app and is in all but the watch; the tables for normalisation and two more files with FDLIBM's numbers were not named; on Apple's systems there were rows for Linux, Windows, the card reader's networks and JmDNS, none of which is in them. **The card reader (`blood/pkg_ocr`) is linked by no app yet**, Android's among them; JmDNS's row was given to Android, which finds devices by its own system. Settled as well: ZXing's NOTICE names Barcode4J, whose work is in two writers that the port does not have; PaddleOCR 2.6 and gVisor have no NOTICE.

## The privacy manifest

Made by `apple-store/privacy.py` for the iPhone app, both extensions and their framework, each from its own finished program, just before signing. Apple's list was read on 31 December (NSPrivacyAccessedAPIType). In place of the hand-written file, which was in no build and wrong in three points:

- **User defaults**: declared, and not called: the welcome page's flag has gone. Not declared any more.
- **A file the person picks** is opened where it lies and its size asked for (`ios/ui_shell/documents_ios.blood`, `document_bytes`): that needs reason `3B52.1` beside `C617.1`. Added.
- The framework of the extensions needs a manifest of its own. It has one.

**`__getdirentries64` is gone** from the iPhone's library with the pinned compiler: folders are read by `getattrlistbulk`, which is public, and is on Apple's list under file timestamps. The library calls `fstat`, `fstatat`, `lstat`, `getattrlistbulk` and nothing else of the list; the watch's library calls nothing of it. A build that names the private one stops now; before, it only said so. `mach_absolute_time` is in the toolkit's `metal_mac.m`, which only a Mac compiles: the build there declares it.

The Mac app gets no manifest: Apple asks for one on iOS and watchOS, and the released Mac app has none. The watch app keeps the released one and is held to it.

## To be seen on a Mac

`scripts/test-now/iphone.sh` and `mac.sh` as they are. New lines to report: every one that begins with `notices:` or `privacy:`. Expected for the iPhone: the app with FileTimestamp C617.1+3B52.1 and SystemBootTime 35F9.1; no fault. If `privacy:` stops the build at a call that has no reason, send the line: the reason is a person's to choose. On the phone and the Mac: Docs, "Open-source components", opens and scrolls.

## For the owner

- **`linux/ui_shell/shell/agreed.blood`** says it agrees a key with the keyring "as libsecret does it" and names three of libsecret's files. libsecret is under the LGPL 2.1. If the code was written with those files open, the notices need a row for it, and whether that is enough is a question for a lawyer; if it was written from the Secret Service's own description, the comment should say so. The Linux session knows which. No row was made.
- "Written after" rows (RustCrypto, ZXing and others) give notice of originals that were read and not copied. Whether that is needed is a lawyer's question; giving it is the careful side.
- The watch shows no notices, as the released one does not; the file is in it.
